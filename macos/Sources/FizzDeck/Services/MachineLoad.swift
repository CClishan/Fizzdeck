import Darwin
import Foundation
import IOKit

struct MachineLoad: Sendable {
    struct CPU: Sendable {
        let user, system, idle, nice: UInt32

        func fraction(since previous: CPU) -> Double? {
            let active = Double(user &- previous.user) + Double(system &- previous.system) + Double(nice &- previous.nice)
            let elapsed = active + Double(idle &- previous.idle)
            return elapsed > 0 ? active / elapsed : nil
        }
    }

    let cpu: CPU?
    let memoryUsed: UInt64?
    let memoryTotal: UInt64
    let gpuFraction: Double?

    static func read() -> Self {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var load = host_cpu_load_info_data_t()
        let loadCapacity = MemoryLayout.size(ofValue: load) / MemoryLayout<integer_t>.size
        var loadCount = mach_msg_type_number_t(loadCapacity)
        let loadResult = withUnsafeMutablePointer(to: &load) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: loadCapacity) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &loadCount)
            }
        }
        let (user, system, idle, nice) = load.cpu_ticks

        let info = ProcessInfo.processInfo
        let total = info.physicalMemory
        var memory = vm_statistics64_data_t()
        let memoryCapacity = MemoryLayout.size(ofValue: memory) / MemoryLayout<integer_t>.size
        var memoryCount = mach_msg_type_number_t(memoryCapacity)
        let memoryResult = withUnsafeMutablePointer(to: &memory) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: memoryCapacity) {
                host_statistics64(host, HOST_VM_INFO64, $0, &memoryCount)
            }
        }
        // Active, wired and compressor pages are an estimate, not Activity Monitor's memory pressure.
        let usedPages = UInt64(memory.active_count) + UInt64(memory.wire_count) + UInt64(memory.compressor_page_count)
        var pageSize: vm_size_t = 0
        let pageResult = host_page_size(host, &pageSize)
        return Self(cpu: loadResult == KERN_SUCCESS ? CPU(user: user, system: system, idle: idle, nice: nice) : nil,
                    memoryUsed: memoryResult == KERN_SUCCESS && pageResult == KERN_SUCCESS && pageSize > 0
                        ? min(total, usedPages * UInt64(pageSize)) : nil,
                    memoryTotal: total, gpuFraction: readGPU())
    }

    private static func readGPU() -> Double? {
        guard let matching = IOServiceMatching("IOAccelerator") else { return nil }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var peak: Double?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            // Driver statistics are optional and may not be exported on every Mac.
            if let statistics = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any], let fraction = gpuFraction(in: statistics) {
                peak = max(peak ?? 0, fraction)
            }
        }
        return peak
    }

    static func gpuFraction(in statistics: [String: Any]) -> Double? {
        for key in ["Device Utilization %", "GPU Activity(%)"] {
            guard let value = statistics[key] as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(),
                  (0...100).contains(value.doubleValue) else { continue }
            return value.doubleValue / 100
        }
        return nil
    }
}

struct MachineStorageVolume: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let free: Int64
    let total: Int64

    var usedFraction: Double { 1 - Double(free) / Double(total) }

    static func readMounted() -> [Self] {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey, .volumeIsLocalKey, .volumeIsReadOnlyKey,
            .volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey,
        ]
        let root = URL(filePath: "/")
        let external = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeIsLocalKey, .volumeIsReadOnlyKey],
                                                              options: .skipHiddenVolumes) ?? []
        return ([root] + external.filter { $0.path.hasPrefix("/Volumes/") }.sorted { $0.path < $1.path }).compactMap { url in
            guard let flags = try? url.resourceValues(forKeys: [.volumeIsLocalKey, .volumeIsReadOnlyKey]),
                  url == root || (flags.volumeIsLocal == true && flags.volumeIsReadOnly == false),
                  let values = try? url.resourceValues(forKeys: keys), let name = values.volumeName,
                  let total = values.volumeTotalCapacity, total > 0,
                  let free = values.volumeAvailableCapacityForImportantUsage else { return nil }
            return Self(id: url.path, name: name, free: max(0, min(Int64(total), free)), total: Int64(total))
        }
    }
}
