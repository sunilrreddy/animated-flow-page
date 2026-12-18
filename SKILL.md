---
name: animated-flow-page
description: "Build a self-contained animated HTML page that shows a process as connected boxes and arrows with live status colors, status tiles, a click popup with a job table, and a replay timeline. Use when the user asks for a flow map, a job or pipeline monitor page, a visual explainer with animation, or a status page for a scheduler or pipeline (JAMS, SQL Agent jobs, an ETL chain, a cutover plan)."
---

# Animated flow page

This skill builds a monitor page for any process made of steps that run in order: one HTML file, no outside libraries, that opens from a file share or a web server.

What the page has:
- Boxes joined by arrows in titled lanes. Box color is the status of the last run.
- Status tiles and a "Needs attention" row at the top.
- A popup on each box with its job table, and what it gets data from and sends data to.
- Live view and Replay. Replay plays the runs back in time order, with a timeline that stays in view while the page scrolls.
- A yellow chomper travels along an arrow into a box that is starting. A purple monster marks a box that failed.

## How to build one

1. **Collect the facts first.** Read the real system (history, definitions, dependencies) with read-only calls. Every box, arrow, status and time must come from that read or from the user. Do not invent an arrow. If a link is a guess, leave it out or ask.
2. **Write a spec file** (JSON, format below). Put it beside the script that will rebuild it.
3. **Build the page:**
   `powershell -NoProfile -ExecutionPolicy Bypass -File <this skill folder>\Build-FlowPage.ps1 -Spec <spec.json> -OutFile <page.html>`
4. **Check it in a browser before showing it.** Serve the folder (`python -m http.server 8766 --bind 127.0.0.1 --directory <folder>`) and open the page. Confirm: no console errors, every box and arrow drawn, no boxes on top of each other, a box popup opens, Replay runs to the end. Stop the server by its process id.
5. **Show the user the local file.** Publishing to any shared place waits for their yes.

For a page that refreshes on a schedule, write a small script that reads the system, writes the spec, and calls `Build-FlowPage.ps1`. Keep the read and the page separate.

## Spec format

`assets\sample-spec.json` is a complete working example. Build it once to see the result.

Top level:

| Field | Meaning |
|---|---|
| `title`, `eyebrow`, `footer` | Page heading, the small line above it, the line at the bottom |
| `help` | List of fixed sentences for "How to read this page" |
| `legendDep`, `legendData` | Legend text for black arrows and blue arrows |
| `lanes` | List of lane titles, top to bottom |
| `tiles` | Up to 6 status tiles: `label`, `value`, `sub`, `status` |
| `nodes` | The boxes (below) |
| `edges` | The arrows (below) |
| `from`, `to`, `updated` | Optional. Replay window and the "Last updated" text. Default: first start to now |
| `history` | Optional link in the header: `href`, `label` |

Each node:

| Field | Meaning |
|---|---|
| `id` | Short unique key, used by edges |
| `title`, `code` | Box name and the small code above it |
| `lane`, `col`, `row` | Position: lane number from 0, then column and row inside the lane. Half rows such as 1.5 are allowed |
| `status` | One of: Success, Executing, Error, Halted, Waiting, Warning, NotRun, Planned, Built, Canceled, NotDue, Off, Monthly |
| `start`, `end` | ISO times of the last run (`2026-12-17T20:30:00`). Replay uses them. Leave `end` out for a running box |
| `progress` | 0 to 1, for a running box |
| `line2`, `line3` | Optional text for the two lines under the title. Default: the run times, the run length and the step count |
| `description`, `notes` | Fixed text and a list of fixed notes for the popup |
| `jobs` | Rows for the popup table: `step`, `name`, `status`, `start`, `end`, `agent` |
| `term` | true for a file source or destination: a small dashed box with no status |
| `repeats` | true for a job that repeats all day |

Each edge: `from`, `to`, `kind`, `evidence`.
- `dep`: runs after (solid black). `data`: data hand-off (blue). `seq` and `plan`: dashed, no animation.
- `evidence` is the one-line reason shown in the popup. For a data hand-off, name the table, file or path it is based on.

## Rules

- **No generated sentences on the page.** Use fixed text and values read from the system. Statuses are decided by the script, one word each.
- **No credentials.** The builder stops if the page contains text that looks like one. Do not put server passwords, tokens or connection strings in a spec.
- **Layout.** Put the main chain left to right in one lane. Keep every box connected to something where the facts allow it. One connected flow reads better than separate panels.
- **Colors and characters are settled.** Failed is orange, waiting amber, success green, running blue, warning purple. The chomper is a plain yellow disc and the monster is the purple horned box. Do not copy characters from the arcade game.
- **Wording in the template is about jobs** ("Jobs in this group", "steps not successful"). For a process that is not made of jobs, edit a copy of `assets\template.html` and pass it with `-Template`.
- **PowerShell 5.1.** Save scripts as UTF-8 with BOM.
