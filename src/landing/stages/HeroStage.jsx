import React from 'react';
import {
  AlertTriangle,
  ArrowUpRight,
  CalendarDays,
  Check,
  ChevronDown,
  ChevronRight,
  Copy,
  Folder,
  LayoutGrid,
  Library,
  MessageSquare,
  PanelLeft,
  Play,
  RefreshCw,
  Search,
  Settings,
  Stethoscope,
} from 'lucide-react';
import { Stage } from '../../stageshow/kit/stage.tsx';
import { Window } from '../../stageshow/kit/window.tsx';
import { Roll } from '../../stageshow/kit/motion/Roll.tsx';
import './HeroStage.css';

const INITIAL = { fresh: false };
const POSTER = { fresh: true };

const PROJECTS = [
  { name: 'Studio Atlas', color: '#6438ff', status: 'warn' },
  { name: 'Tempo Kit', color: '#0f9f6e', status: 'ok' },
  { name: 'Rendu Process', color: '#d97706', status: 'warn' },
  { name: 'Field Notes', color: '#3b82f6', status: 'ok' },
  { name: 'Boreal Lab', color: '#0ea5e9', status: 'ok' },
];

async function heroScript(a) {
  await a.wait(1700);
  a.mark('new-session');
  await a.set({ fresh: true });
  await a.wait(2800);
}

function HeroSidebar({ copy }) {
  const nav = copy.nav;
  return (
    <div className="fzs-hw-side">
      <div className="fzs-hw-side-search">
        <Search size={10} strokeWidth={2.2} aria-hidden="true" />
        <span>{copy.search}</span>
        <kbd>⌘K</kbd>
      </div>

      <nav className="fzs-hw-nav" aria-label="FizzDeck">
        <div className="fzs-hw-nav-row" data-on="true">
          <LayoutGrid size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.workbench}</span>
        </div>
        <div className="fzs-hw-nav-row">
          <MessageSquare size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.chats}</span>
        </div>
        <div className="fzs-hw-nav-row">
          <Library size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.library}</span>
          <em>5</em>
        </div>
        <div className="fzs-hw-nav-row">
          <Stethoscope size={11} strokeWidth={1.9} aria-hidden="true" />
          <span>{nav.doctor}</span>
          <em>3</em>
        </div>
      </nav>

      <div className="fzs-hw-watch">
        <span>{copy.watch}</span>
        <ChevronDown size={9} strokeWidth={2} aria-hidden="true" />
      </div>

      <div className="fzs-hw-projects">
        {PROJECTS.map((project, index) => (
          <div className="fzs-hw-project" data-on={index === 0 ? 'true' : 'false'} key={project.name}>
            <i style={{ background: project.color }} />
            <span>{project.name}</span>
            {project.status === 'warn' && <b />}
          </div>
        ))}
      </div>

      <div className="fzs-hw-side-foot">
        <div className="fzs-hw-disk">
          <span>{copy.disk}</span>
          <b><i /></b>
        </div>
        <Settings size={10} strokeWidth={1.8} aria-hidden="true" />
      </div>
    </div>
  );
}

function HeroTools() {
  return (
    <div className="fzs-hw-tools">
      <span><PanelLeft size={10} strokeWidth={1.9} aria-hidden="true" /></span>
      <span><RefreshCw size={10} strokeWidth={1.9} aria-hidden="true" /></span>
      <span><Folder size={10} strokeWidth={1.9} aria-hidden="true" /></span>
    </div>
  );
}

function CardHead({ icon, title, count }) {
  return (
    <div className="fzs-hw-card-head">
      <span className="fzs-hw-card-icon">{icon}</span>
      <b>{title}</b>
      <em>{count}</em>
      <ChevronDown size={9} strokeWidth={2} aria-hidden="true" />
    </div>
  );
}

function TodoCard({ copy, fresh }) {
  return (
    <section className="fzs-hw-card fzs-hw-todo">
      <CardHead icon={<Play size={10} strokeWidth={1.9} aria-hidden="true" />} title={copy.todoTitle} count={copy.todoCount} />

      <div className="fzs-hw-session">
        <div className="fzs-hw-session-top">
          <span className="fzs-hw-session-dot" data-fresh={fresh ? 'true' : 'false'} />
          <b>{copy.freshProject}</b>
          <span className="fzs-hw-mark" data-show={fresh ? 'true' : 'false'}>
            <Check size={7} strokeWidth={2.8} aria-hidden="true" />
            {copy.mark}
          </span>
          <ArrowUpRight className="fzs-hw-ext" size={8} strokeWidth={1.8} aria-hidden="true" />
        </div>

        <div className="fzs-hw-session-title">
          <Roll align="start">{fresh ? copy.freshTitle : copy.oldTitle}</Roll>
        </div>
        <div className="fzs-hw-session-meta">
          <Roll align="start">{fresh ? copy.freshTime : copy.oldTime}</Roll>
          <span>{copy.sessionMeta}</span>
        </div>

        <div className="fzs-hw-session-actions">
          <span className="fzs-hw-ghost"><Copy size={8} strokeWidth={1.8} aria-hidden="true" />{copy.handoff}</span>
          <span className="fzs-hw-chev"><ChevronDown size={8} strokeWidth={2} aria-hidden="true" /></span>
          <span className="fzs-hw-primary"><Play size={7} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />{copy.resume}</span>
        </div>
      </div>

      {copy.otherRows.map((row) => (
        <div className="fzs-hw-row" key={row.project}>
          <i />
          <div>
            <b>{row.project}</b>
            <span>{row.title}</span>
            <small>{row.meta}</small>
          </div>
          <ChevronRight size={10} strokeWidth={1.8} aria-hidden="true" />
          <span className="fzs-hw-soft"><Play size={7} strokeWidth={1.6} aria-hidden="true" />{copy.resumeShort}</span>
        </div>
      ))}
    </section>
  );
}

function AttentionCard({ copy }) {
  return (
    <section className="fzs-hw-card fzs-hw-attention">
      <CardHead icon={<AlertTriangle size={10} strokeWidth={1.9} aria-hidden="true" />} title={copy.attentionTitle} count={copy.attentionCount} />
      {copy.attentionRows.map((row) => (
        <div className="fzs-hw-attention-row" key={row.project}>
          <i />
          <div>
            <div className="fzs-hw-attention-title">
              <b>{row.project}</b>
              <span>{row.warning}</span>
            </div>
            <small>{row.detail}</small>
          </div>
          <ChevronRight size={10} strokeWidth={1.8} aria-hidden="true" />
        </div>
      ))}
    </section>
  );
}

function WeekCard({ copy }) {
  return (
    <section className="fzs-hw-card fzs-hw-week">
      <div className="fzs-hw-card-head">
        <span className="fzs-hw-card-icon"><CalendarDays size={10} strokeWidth={1.9} aria-hidden="true" /></span>
        <b>{copy.weekTitle}</b>
        <em>{copy.weekMeta}</em>
      </div>
      <div className="fzs-hw-week-grid">
        {copy.weekDays.map((day, dayIndex) => (
          <div className="fzs-hw-day" key={day}>
            <span>{day}</span>
            <div className="fzs-hw-day-tiles">
              {copy.weekTiles
                .filter((tile) => tile.day === dayIndex)
                .map((tile, index) => (
                  <b className="fzs-hw-tile" data-tone={tile.tone} key={`${tile.label}-${index}`}>
                    {tile.label}
                  </b>
                ))}
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}

export function HeroStage({ copy }) {
  return (
    <Stage
      width={760}
      height={495}
      initial={INITIAL}
      poster={POSTER}
      script={heroScript}
      play="once"
      className="fzs-hw-stage"
      fidelity="standard"
      greys="cool"
      accent="#6438ff"
    >
      {(state) => (
        <Window
          className="fzs-hw-window"
          sidebar={<HeroSidebar copy={copy} />}
          sidebarWidth={160}
          lightsSize="large"
          lead={<HeroTools />}
          toolbar={<Search size={11} strokeWidth={1.8} aria-hidden="true" />}
        >
          <div className="fzs-hw-main">
            <header className="fzs-hw-head">
              <div>
                <div className="fzs-hw-greeting">{copy.greeting}</div>
                <h3>{copy.headline}</h3>
              </div>
              <div className="fzs-hw-stats">
                <span>{copy.stats}</span>
                <b>{copy.review}<ArrowUpRight size={8} strokeWidth={1.9} aria-hidden="true" /></b>
              </div>
            </header>

            <div className="fzs-hw-grid">
              <TodoCard copy={copy} fresh={state.fresh} />
              <AttentionCard copy={copy} />
            </div>

            <WeekCard copy={copy} />
          </div>
        </Window>
      )}
    </Stage>
  );
}
