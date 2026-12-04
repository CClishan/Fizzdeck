const WORKING_CLIPS = ['Working_A', 'Working_B', 'Working_C', 'Working_D', 'Working_E', 'Working_F'];

const RAW_STATES = {
  idle: { clips: ['Idle_B', 'Idle_B', 'Idle_D', 'Idle_B', 'Idle_A'] },
  listening: { clips: ['Idle_D'], face: 'calm' },
  thinking: { clips: ['Idle_B'], morph: 'thinking' },
  streaming: { clips: ['Streaming_A', 'Streaming_B', 'Streaming_C'] },
  searching: { clips: ['Idle_B'], morph: 'radar' },
  reading: { clips: WORKING_CLIPS },
  working: { clips: WORKING_CLIPS },
  coding: { clips: WORKING_CLIPS },
  running: { clips: WORKING_CLIPS },
  computing: { clips: WORKING_CLIPS },
  controlling: { clips: WORKING_CLIPS },
  waiting: { clips: ['Idle_B'], morph: 'orbit' },
  blocked: { clips: ['Blocked_A'], next: 'drowsy', holdSeconds: 120 },
  finished: { clips: ['Done_B', 'Done_A'], face: 'happy', next: 'idle' },
  failed: { clips: ['Blocked_B'], next: 'idle' },
  sleeping: { clips: ['Idle_B'], face: 'sleepy' },
  waking: { clips: ['Idle_B'], face: 'surprised', next: 'idle', holdSeconds: 1.6 },
  happy: { clips: ['Done_A'] },
  excited: { clips: ['Done_C'] },
  laughing: { clips: ['Done_B'] },
  proud: { clips: ['Marketing_B'] },
  curious: { clips: ['Working_B'], face: 'inspecting' },
  playful: { clips: ['Bodymoves_A'] },
  shy: { clips: ['Idle_D'], face: 'calm' },
  surprised: { clips: ['Idle_B'], face: 'surprised' },
  suspicious: { clips: ['Idle_D'], face: 'squinted' },
  angry: { clips: ['Blocked_A'], face: 'squinted' },
  confused: { clips: ['Blocked_A'] },
  sad: { clips: ['Blocked_B'] },
  drowsy: { clips: ['Blocked_C'] },
  bored: { clips: ['Idle_B'], face: 'sleepy' },
  scared: { clips: ['Idle_D'], face: 'surprised' },
  celebrate: { clips: ['Rotation_A'], face: 'happy' },
  approving: { clips: ['Rotation_C'], next: 'idle' },
  orbit: { clips: ['Idle_B'], morph: 'orbit' },
  radar: { clips: ['Idle_B'], morph: 'radar' },
  progress: { clips: ['Idle_B'], morph: 'progress' },
  spawning: { clips: ['Idle_B'], morph: 'spawning' },
  loading: { clips: ['Idle_B'], morph: 'progress' },
  dictating: { clips: ['Idle_B'], morph: 'dictating' },
  sending: { clips: ['Idle_B'], morph: 'sending' },
  receiving: { clips: ['Idle_B'], morph: 'receiving' },
  uploading: { clips: ['Idle_B'], morph: 'uploading' },
  writing: { clips: ['Idle_B'], morph: 'writing' },
  alerting: { clips: ['Idle_B'], morph: 'alerting' },
  bouncing: { clips: ['Idle_B'], morph: 'bouncing' },
  'powering-down': { clips: ['Idle_B'], morph: 'powering-down' },
  humming: { clips: ['Idle_B'], face: 'calm' },
  notifying: { clips: ['Done_B'], face: 'surprised' },
  dragging: { clips: ['Idle_B'], face: 'surprised' },
  logo: { clips: ['Logo_A', 'Logo_B'] },
  showcase: { clips: ['Marketing_A', 'Marketing_B', 'Marketing_C', 'Marketing_D'] },
  turntable: { clips: ['Rotation_B'] },
};

const GROUPS = [
  {
    id: 'lifecycle',
    label: '生命周期',
    states: [
      'idle', 'listening', 'thinking', 'streaming', 'searching', 'reading', 'working',
      'coding', 'running', 'computing', 'controlling', 'waiting', 'blocked', 'finished',
      'failed', 'sleeping', 'waking',
    ],
  },
  {
    id: 'reactions',
    label: '反应',
    states: [
      'happy', 'excited', 'laughing', 'proud', 'curious', 'playful', 'shy', 'surprised',
      'suspicious', 'angry', 'confused', 'sad', 'drowsy', 'bored', 'scared', 'celebrate',
      'approving',
    ],
  },
  {
    id: 'morphs',
    label: '形变',
    states: [
      'orbit', 'radar', 'progress', 'spawning', 'loading', 'dictating', 'sending',
      'receiving', 'uploading', 'writing', 'alerting', 'bouncing', 'powering-down',
    ],
  },
  { id: 'product', label: '产品', states: ['humming', 'notifying', 'dragging'] },
  { id: 'brand', label: '品牌', states: ['logo', 'showcase', 'turntable'] },
];

const LABELS = {
  idle: '空闲',
  listening: '聆听',
  thinking: '思考',
  streaming: '流式输出',
  searching: '搜索',
  reading: '阅读',
  working: '工作',
  coding: '编码',
  running: '运行',
  computing: '计算',
  controlling: '控制',
  waiting: '等待',
  blocked: '受阻',
  finished: '完成',
  failed: '失败',
  sleeping: '睡眠',
  waking: '醒来',
  happy: '开心',
  excited: '兴奋',
  laughing: '大笑',
  proud: '自豪',
  curious: '好奇',
  playful: '俏皮',
  shy: '害羞',
  surprised: '惊讶',
  suspicious: '怀疑',
  angry: '生气',
  confused: '困惑',
  sad: '难过',
  drowsy: '困倦',
  bored: '无聊',
  scared: '害怕',
  celebrate: '庆祝',
  approving: '赞许',
  orbit: '环绕',
  radar: '雷达',
  progress: '进度',
  spawning: '生成',
  loading: '加载',
  dictating: '听写',
  sending: '发送',
  receiving: '接收',
  uploading: '上传',
  writing: '书写',
  alerting: '提醒',
  bouncing: '弹跳',
  'powering-down': '关机',
  humming: '哼唱',
  notifying: '通知',
  dragging: '拖拽',
  logo: '标识',
  showcase: '展示',
  turntable: '转台',
};

const CURATED_IDS = [
  'idle', 'listening', 'thinking', 'working', 'curious',
  'blocked', 'finished', 'failed', 'sleeping', 'celebrate',
];

const CURATED_DETAILS = {
  idle: 'Idle_B ×2 / Idle_D / Idle_A · 24.0s 循环',
  listening: 'Idle_D · calm 表情',
  thinking: 'Idle_B · thinking 形变',
  working: 'Working_A–F 六条 clip 循环',
  curious: 'Working_B · inspecting 表情',
  blocked: 'Blocked_A · 数据里 120s 后转 drowsy',
  finished: 'Done_B → Done_A · happy',
  failed: 'Blocked_B · sad',
  sleeping: 'Idle_B · sleepy',
  celebrate: 'Rotation_A · happy',
};

const GROUP_BY_STATE = new Map(
  GROUPS.flatMap((group) => group.states.map((stateId) => [stateId, group])),
);

export const ALL_STATES = Object.entries(RAW_STATES).map(([id, definition]) => {
  const group = GROUP_BY_STATE.get(id);
  const face = definition.face || null;
  const morph = definition.morph || null;
  return {
    ...definition,
    id,
    label: LABELS[id] || id,
    group: group?.id || 'other',
    groupLabel: group?.label || '其他',
    expression: face || 'neutral',
    detail: CURATED_DETAILS[id]
      || [
        `${definition.clips.length} 条 clip`,
        face ? face : null,
        morph ? `${morph} 形变` : null,
      ].filter(Boolean).join(' · '),
  };
});

const STATE_BY_ID = new Map(ALL_STATES.map((state) => [state.id, state]));

export const STATE_GROUPS = GROUPS.map((group) => ({
  ...group,
  states: group.states.map((id) => STATE_BY_ID.get(id)).filter(Boolean),
}));

export const CURATED_STATES = CURATED_IDS.map((id) => STATE_BY_ID.get(id)).filter(Boolean);

export function stateDefinition(stateId) {
  return STATE_BY_ID.get(stateId) || null;
}
