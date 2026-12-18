# animated-flow-page

An agent skill for AI coding assistants. It builds one self-contained HTML page that shows a process as connected boxes and arrows, with status colors, status tiles, a popup with a job table on each box, and a replay timeline.

## Install

Clone this repository into the skills folder of your AI coding assistant, then start a new chat:

    git clone https://github.com/sunilrreddy/animated-flow-page "<your skills folder>\animated-flow-page"

Or download the ZIP from GitHub and unzip it into that folder as `animated-flow-page`. Any assistant that reads skills in the `SKILL.md` format can use it.

## Try it

    powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-FlowPage.ps1 -Spec .\assets\sample-spec.json -OutFile .\sample.html

Open `sample.html` in a browser and select Replay. The sample data is made up.

## Use it

Ask the agent for "an animated flow page for <your process>". It reads your system, writes a spec file in the format `SKILL.md` describes, and runs the builder.

## Needs

Windows PowerShell 5.1 or later and a browser. No other installs. The page loads nothing from the internet.
