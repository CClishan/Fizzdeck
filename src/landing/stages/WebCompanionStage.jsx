import React from 'react';
import {
  Check,
  FolderGit2,
  MessageSquare,
  Play,
  Search,
  Settings,
  Terminal,
} from 'lucide-react';
import wordmark from '../../assets/fizzdeck-wordmark.svg';
import { Stage } from '../../stageshow/kit/stage.tsx';
import { Window } from '../../stageshow/kit/window.tsx';
import './WebCompanionStage.css';

const PROJECTS = ['Studio Atlas', 'Tempo Kit', 'Rendu Process', 'Field Notes'];

function WebSidebar({ copy }) {
  return (
    <aside className="fzs-web-side">
      <div className="fzs-web-brand">
        <img src={wordmark} alt="" width="78" height="15" />
        <Settings size={11} strokeWidth={1.8} aria-hidden="true" />
      </div>
      <div className="fzs-web-search">
        <Search size={9} strokeWidth={2.1} aria-hidden="true" />
        <span>{copy.search}</span>
        <kbd>⌘K</kbd>
      </div>
      <nav className="fzs-web-nav" aria-label="FizzDeck">
        <div data-on="true"><FolderGit2 size={10} strokeWidth={1.9} aria-hidden="true" /><span>{copy.workbench}</span></div>
        <div><MessageSquare size={10} strokeWidth={1.9} aria-hidden="true" /><span>{copy.library}</span><em>16</em></div>
        <div><Terminal size={10} strokeWidth={1.9} aria-hidden="true" /><span>{copy.cleanup}</span><em>2.4 GB</em></div>
      </nav>
      <div className="fzs-web-side-label">{copy.projects}</div>
      <div className="fzs-web-project-list">
        {PROJECTS.map((project, index) => (
          <div data-on={index === 0 ? 'true' : 'false'} key={project}>
            <i />
            <span>{project}</span>
            {index === 0 && <b />}
          </div>
        ))}
      </div>
      <div className="fzs-web-disk">{copy.disk}</div>
    </aside>
  );
}

function SessionRow({ row, compact }) {
  return (
    <div className="fzs-web-session">
      <span className="fzs-web-session-icon"><MessageSquare size={10} strokeWidth={1.9} aria-hidden="true" /></span>
      <div className="fzs-web-session-main">
        <strong>{row.title}</strong>
        <span>{row.meta}</span>
      </div>
      {!compact && (
        <span className="fzs-web-session-action">
          {row.action === 'resume'
            ? <Play size={7} fill="currentColor" strokeWidth={1.4} aria-hidden="true" />
            : <Terminal size={7} strokeWidth={1.9} aria-hidden="true" />}
          {row.actionLabel}
        </span>
      )}
    </div>
  );
}

function WebMain({ copy, compact }) {
  const stats = compact ? copy.stats.slice(0, 2) : copy.stats;
  const sessions = compact ? copy.sessions.slice(0, 1) : copy.sessions;

  return (
    <div className="fzs-web-main">
      <header className="fzs-web-top">
        <span>{copy.workspace}</span>
        <span className="fzs-web-spacer" />
        <span className="fzs-web-local"><i />{copy.local}</span>
        <Settings size={11} strokeWidth={1.8} aria-hidden="true" />
      </header>

      <div className="fzs-web-content">
        <div className="fzs-web-project">
          <span className="fzs-web-project-icon"><FolderGit2 size={17} strokeWidth={1.8} aria-hidden="true" /></span>
          <div className="fzs-web-project-copy">
            <strong>{copy.project}</strong>
            <span>{copy.path}</span>
          </div>
          <div className="fzs-web-chips">
            {copy.chips.map((chip) => <span key={chip}>{chip}</span>)}
          </div>
          {!compact && <span className="fzs-web-copy">{copy.copyPath}</span>}
        </div>

        <div className="fzs-web-tabbar">
          <div className="fzs-web-tabs">
            {copy.tabs.map((tab, index) => (
              <span data-on={index === 0 ? 'true' : 'false'} key={tab}>{tab}</span>
            ))}
          </div>
        </div>

        <div className="fzs-web-stats">
          {stats.map((stat) => (
            <div key={stat.label}>
              <span>{stat.label}</span>
              <strong>{stat.value}</strong>
              <em>{stat.meta}</em>
            </div>
          ))}
        </div>

        <div className="fzs-web-panels">
          <section className="fzs-web-panel">
            <div className="fzs-web-panel-head">
              <strong>{copy.sessionsTitle}</strong>
              <span>{copy.sessionsMeta}</span>
            </div>
            {sessions.map((row) => <SessionRow row={row} compact={compact} key={row.title} />)}
            {!compact && (
              <div className="fzs-web-command">
                <Terminal size={9} strokeWidth={1.9} aria-hidden="true" />
                <code>git fetch --all</code>
                <span>{copy.commandCopied}</span>
                <Check size={8} strokeWidth={2.8} aria-hidden="true" />
              </div>
            )}
          </section>

          {!compact && (
            <section className="fzs-web-panel fzs-web-activity">
              <div className="fzs-web-panel-head">
                <strong>{copy.activityTitle}</strong>
                <span>{copy.activityMeta}</span>
              </div>
              {copy.activity.map((row) => (
                <div className="fzs-web-activity-row" key={row.title}>
                  <i data-tone={row.tone} />
                  <div>
                    <strong>{row.title}</strong>
                    <span>{row.meta}</span>
                  </div>
                  <em>{row.time}</em>
                </div>
              ))}
            </section>
          )}
        </div>
      </div>
    </div>
  );
}

export function WebCompanionStage({ copy }) {
  return (
    <Stage
      width={1080}
      height={560}
      compact={{ below: 820, width: 358, height: 390 }}
      className="fzs-web-stage"
      fidelity="standard"
      greys="cool"
      accent="#6438ff"
    >
      {(state, rect, layout) => {
        const compact = layout === 'compact';
        return (
          <Window
            className={`fzs-web-window${compact ? ' is-compact' : ''}`}
            url={copy.url}
            nav
            tabs={compact ? undefined : [copy.browserTab]}
          >
            <div className="fzs-web-shell">
              {!compact && <WebSidebar copy={copy.sidebar} />}
              <WebMain copy={copy} compact={compact} />
            </div>
          </Window>
        );
      }}
    </Stage>
  );
}
