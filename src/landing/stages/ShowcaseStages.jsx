import React from 'react';
import {
  AlertTriangle,
  ArrowLeft,
  Check,
  ChevronDown,
  FileText,
  Folder,
  GitBranch,
  MessageSquare,
  Play,
  RotateCcw,
  Search,
  Settings,
  ShieldCheck,
  Stethoscope,
  Terminal,
} from 'lucide-react';
import { Stage } from '../../stageshow/kit/stage.tsx';
import { Bar, Window } from '../../stageshow/kit/window.tsx';
import { Row } from '../../stageshow/kit/parts/Row.tsx';
import { Badge } from '../../stageshow/kit/controls/Badge.tsx';
import './ShowcaseStages.css';

const SIDEBAR_PROJECTS = [
  { name: 'Studio Atlas', color: '#6438ff' },
  { name: 'Tempo Kit', color: '#0f9f6e' },
  { name: 'Rendu Process', color: '#d97706' },
  { name: 'Field Notes', color: '#3b82f6' },
];

function ViewTabs({ labels, activeIndex }) {
  return (
    <div className="fzs-sc-bar-tools">
      <div className="fzs-sc-tabs" role="presentation">
        {labels.map((label, index) => (
          <span key={label} data-on={index === activeIndex ? 'true' : 'false'}>
            {label}
          </span>
        ))}
      </div>
    </div>
  );
}

function Sidebar({ copy }) {
  const { nav } = copy.window;
  return (
    <div className="fzs-sc-side">
      <div className="fzs-sc-side-search">
        <Search size={10} strokeWidth={2.2} aria-hidden="true" />
        <span>{copy.window.search}</span>
        <kbd>⌘K</kbd>
      </div>

      <nav className="fzs-sc-nav" aria-label="FizzDeck">
        <div className="fzs-sc-nav-row" data-on="true">
          <MessageSquare size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.workbench}</span>
        </div>
        <div className="fzs-sc-nav-row">
          <MessageSquare size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.conversations}</span>
        </div>
        <div className="fzs-sc-nav-row">
          <Folder size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.library}</span>
          <em>5</em>
        </div>
        <div className="fzs-sc-nav-row">
          <Stethoscope size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.doctor}</span>
          <em>3</em>
        </div>
      </nav>

      <div className="fzs-sc-watch">
        <span>{copy.window.watch}</span>
        <ChevronDown size={9} strokeWidth={2} aria-hidden="true" />
      </div>

      <div className="fzs-sc-projects">
        {SIDEBAR_PROJECTS.map((project, index) => (
          <div className="fzs-sc-project-row" data-on={index === 0 ? 'true' : 'false'} key={project.name}>
            <i style={{ background: project.color }} />
            <span>{project.name}</span>
          </div>
        ))}
      </div>

      <div className="fzs-sc-side-foot">
        <div className="fzs-sc-disk">
          <span>{copy.window.disk}</span>
          <b><i /></b>
        </div>
        <Settings size={10} strokeWidth={1.8} aria-hidden="true" />
      </div>
    </div>
  );
}

function ProjectHeader({ copy, cta, ctaIcon }) {
  return (
    <div className="fzs-sc-project">
      <span className="fzs-sc-back">
        <ArrowLeft size={11} strokeWidth={2} aria-hidden="true" />
      </span>
      <div className="fzs-sc-project-main">
        <div className="fzs-sc-project-title">{copy.window.project}</div>
        <div className="fzs-sc-project-path">{copy.window.path}</div>
        <div className="fzs-sc-chips">
          {copy.window.chips.map((chip) => <span key={chip}>{chip}</span>)}
        </div>
      </div>
      <span className="fzs-sc-continue">
        {ctaIcon}
        {cta}
      </span>
    </div>
  );
}

function ShowcaseFrame({ copy, activeIndex, cta, ctaIcon, children }) {
  return (
    <Stage
      width={540}
      height={352}
      fill
      className="fzs-sc-stage"
      fidelity="standard"
      greys="cool"
      accent="#6438ff"
    >
      {() => (
        <Window
          className="fzs-sc-window"
          sidebar={<Sidebar copy={copy} />}
          sidebarWidth={138}
          sidebarStyle="floating"
          lightsSize="large"
          lead={<ViewTabs labels={copy.window.tabs} activeIndex={activeIndex} />}
        >
          <ProjectHeader copy={copy} cta={cta} ctaIcon={ctaIcon} />
          {children}
        </Window>
      )}
    </Stage>
  );
}

function MemoryBody({ copy }) {
  const { memory } = copy;
  return (
    <div className="fzs-sc-body fzs-sc-body--memory">
      <div className="fzs-sc-searchline">
        <Search size={11} strokeWidth={2.1} aria-hidden="true" />
        <strong>{memory.query}</strong>
        <span className="fzs-sc-searchmeta">{memory.results}</span>
        <span className="fzs-sc-searchkey">⌘K</span>
      </div>

      <div className="fzs-sc-section-head">
        <span>{memory.today}</span>
        <em>{memory.scope}</em>
      </div>

      <div className="fzs-sc-conv-list">
        <Row
          selected
          pad={8}
          className="fzs-sc-conv fzs-sc-conv--selected"
          lead={<span className="fzs-sc-conv-dot" />}
          title={<span>{memory.selected.title}</span>}
          subtitle={<span>{memory.selected.subtitle}</span>}
        >
          <span className="fzs-sc-resume">
            <Play size={8} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />
            {memory.selected.action}
          </span>
        </Row>

        {memory.rows.map((row) => (
          <Row
            key={row.project}
            pad={8}
            className="fzs-sc-conv"
            lead={<span className="fzs-sc-conv-dot" data-project={row.project} />}
            title={<Bar w={row.width} h={6} tone={3} />}
            subtitle={<span>{row.project} · {row.model}</span>}
            meta={<span>{row.time}</span>}
          />
        ))}

        <Row
          pad={8}
          className="fzs-sc-conv fzs-sc-conv--tail"
          lead={<span className="fzs-sc-conv-dot" data-project="tail" />}
          title={<Bar w={160} h={6} tone={2} />}
          subtitle={<Bar w={104} h={5} tone={2} />}
          meta={<Bar w={28} h={5} tone={2} />}
        />
      </div>
    </div>
  );
}

function VersionBody({ copy }) {
  const { rewind } = copy;
  return (
    <div className="fzs-sc-body fzs-sc-body--version">
      <div className="fzs-sc-status">
        <span className="fzs-sc-status-mark"><GitBranch size={12} strokeWidth={1.9} aria-hidden="true" /></span>
        <div className="fzs-sc-status-copy">
          <strong>{rewind.status}</strong>
          <span>{rewind.statusMeta}</span>
        </div>
        <span className="fzs-sc-save">{rewind.save}</span>
      </div>

      <div className="fzs-sc-diff">
        <div className="fzs-sc-diff-head">
          <span className="fzs-sc-file-mark">M</span>
          <FileText size={10} strokeWidth={1.9} aria-hidden="true" />
          <span className="fzs-sc-file-name">{rewind.file}</span>
          <span className="fzs-sc-delta">{rewind.delta}</span>
        </div>
        <div className="fzs-sc-code">
          {rewind.diff.map((line) => (
            <div data-tone={line.tone} key={line.text}>{line.text}</div>
          ))}
        </div>
        <div className="fzs-sc-diff-foot">
          <span><ShieldCheck size={9} strokeWidth={1.9} aria-hidden="true" />{rewind.diffMeta}</span>
          <span className="fzs-sc-restore">
            <RotateCcw size={9} strokeWidth={2} aria-hidden="true" />
            {rewind.restore}
          </span>
        </div>
      </div>

      <div className="fzs-sc-history-head">
        <span>{rewind.history}</span>
        <em>{rewind.historyMeta}</em>
      </div>
      <div className="fzs-sc-history">
        {rewind.historyRows.map((row) => (
          <div className="fzs-sc-history-row" key={row.hash}>
            <span className="fzs-sc-hash">{row.hash}</span>
            <span className="fzs-sc-history-label">{row.label}</span>
            <span className="fzs-sc-history-kind" data-kind={row.kindKey}>{row.kind}</span>
            <span className="fzs-sc-history-time">{row.time}</span>
          </div>
        ))}
        <div className="fzs-sc-history-row fzs-sc-history-row--tail" aria-hidden="true">
          <Bar w={34} h={5} tone={2} />
          <Bar w={132} h={5} tone={2} />
          <Bar w={28} h={5} tone={2} />
        </div>
      </div>
    </div>
  );
}

function RunBody({ copy }) {
  const { run } = copy;
  return (
    <div className="fzs-sc-body fzs-sc-body--run">
      <div className="fzs-sc-run-head">
        <strong>{run.heading}</strong>
        <span>{run.summary}</span>
        <em><RotateCcw size={8} strokeWidth={2.1} aria-hidden="true" />{run.recheck}</em>
      </div>

      <div className="fzs-sc-checks">
        {run.checks.map((check) => (
          <div className="fzs-sc-check" key={check.label}>
            <span className="fzs-sc-check-icon">
              <Check size={9} strokeWidth={2.8} aria-hidden="true" />
            </span>
            <span>
              <small>{check.label}</small>
              <b>{check.value}</b>
            </span>
          </div>
        ))}
      </div>

      <div className="fzs-sc-port">
        <span className="fzs-sc-port-icon">
          <AlertTriangle size={12} strokeWidth={2} aria-hidden="true" />
        </span>
        <div className="fzs-sc-port-copy">
          <div className="fzs-sc-port-title">
            <b>{run.portLabel}</b>
            <Badge tone="warning">{run.portBadge}</Badge>
          </div>
          <p>{run.portTitle}</p>
          <small>{run.portBody}</small>
        </div>
        <span className="fzs-sc-port-action">
          <Play size={8} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />
          {run.action}
        </span>
      </div>

      <div className="fzs-sc-term">
        <div className="fzs-sc-term-head">
          <span>{run.terminal.title}</span>
          <em>{run.terminal.meta}</em>
        </div>
        <div className="fzs-sc-term-line">
          <Terminal size={9} strokeWidth={1.9} aria-hidden="true" />
          <code>$ {run.terminal.command}</code>
          <span>{run.terminal.state}</span>
        </div>
      </div>
    </div>
  );
}

export function MemoryStage({ copy }) {
  return (
    <ShowcaseFrame
      copy={copy}
      activeIndex={0}
      cta={copy.window.continueCta}
      ctaIcon={<Play size={8} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />}
    >
      <MemoryBody copy={copy} />
    </ShowcaseFrame>
  );
}

export function VersionStage({ copy }) {
  return (
    <ShowcaseFrame
      copy={copy}
      activeIndex={2}
      cta={copy.window.continueCta}
      ctaIcon={<Play size={8} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />}
    >
      <VersionBody copy={copy} />
    </ShowcaseFrame>
  );
}

export function RunStage({ copy }) {
  return (
    <ShowcaseFrame
      copy={copy}
      activeIndex={1}
      cta={copy.run.headerCta}
      ctaIcon={<Play size={8} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />}
    >
      <RunBody copy={copy} />
    </ShowcaseFrame>
  );
}

export const SHOWCASE_STAGES = {
  workbench: MemoryStage,
  git: VersionStage,
  services: RunStage,
};
