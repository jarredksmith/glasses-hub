# Glasses Hub mini-apps (RayNeo SDK)

Apps here are built with RayNeo's `@rayneo/rapp-pack` SDK. They run inside the RayNeo AI App and show on
the iO glasses, unlike the iPhone and Android apps, which talk to the glasses over Bluetooth themselves.

## lab

A test app that finds out what a mini-app can really do on a given phone and pair of glasses. Four buttons
on the glasses:

- **Keys**: lists each crown turn, press, hold and touch that reaches the app, with its key code.
- **Motion**: head-motion data from the glasses, with the rate it arrives at.
- **Speech**: speech to text through the glasses' microphone.
- **Info**: screen size, motion parts, speech sources and microphones on offer.

Everything found is also listed on the phone page, newest first.

## Run it

Needs Node.js 22.18+ (or 24.11+), the glasses on firmware 1.0.7.11 or later, and the phone on the same
Wi-Fi as the computer.

    cd rapp/lab
    npm install
    npm run dev

Then in the RayNeo AI App open DevTool, choose "Project live updates", and scan the QR code the command
shows. `npm run build` makes `build/lab.rpk`, signed for development only.

## reader

A teleprompter. The script is typed or pasted on the phone and shown on the glasses a row to a line, in the
glasses' green on black, with the line to read at full brightness and the rest dimmed. It follows RayNeo's
glasses interface guide: 20, 24 or 28 px text, four to six rows, content inside the safe margins, and
controls that need only the crown's turn and click.

- Paused: the bottom row is a menu (Start or Resume, Top, Hide). Turn to choose, click to pick.
- Scrolling: a turn moves one line, a click pauses. It stops by itself at the end.
- Hide leaves nothing lit; a click brings it back. Holding the crown leaves the app (the glasses do that).

Crown key codes on the iO, found with the lab app: click 13, forward 39, back 37. A page with buttons on
it uses turns to move the highlight and the app never sees them, so the reader page has none.
