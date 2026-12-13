# Glasses Hub mini-apps (RayNeo SDK)

Apps here are built with RayNeo's `@rayneo/rapp-pack` SDK. They run inside the RayNeo AI App and show on
the iO glasses, unlike the iPhone and Android apps, which talk to the glasses over Bluetooth themselves.

## lab

A test app that finds out what a mini-app can really do on a given phone and pair of glasses. The glasses
show a menu of twelve tests; the crown moves the highlight and a click runs one. Each test is a bare page,
so the crown reaches the app, and a click goes back to the menu.

- **Keys**: counts each crown turn, click and touch that reaches the app, with its key code (25 seconds).
- **Motion**: head-motion numbers from the glasses and the rate they arrive at.
- **Level**: a drawn horizon line that follows the head.
- **Draw**: canvas drawing: a moving dot at 5 to 60 redraws a second, shapes, an image, measured text.
- **Video**: a short clip packed in the app.
- **Camera**: opens the phone's camera and tries to show it live on the glasses.
- **Photo**: takes a photo on the phone, copies it to the glasses and shows it.
- **Mic**: raw sound from the glasses' microphone as a level bar.
- **Speech**: speech to text through the glasses' microphone.
- **Anim**: a Lottie animation.
- **Net**: a web request and the phone's location.
- **Info**: what the phone and glasses say they offer.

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

## news

News from RSS feeds (NPR, BBC, Hacker News), read on the glasses. Each mode is its own page:

- Card: the source as a solid tag, the place in the list and the story's age, then one headline in a frame
  with its picture beside it, a bar for how far through the list, and the next headline dimmed. A new
  headline slides in and fades up.
- Story: click a headline. The feed's summary shows at once while the full text is fetched (NPR from its
  plain-text edition, BBC from the article page) and set a page at a time, with a bar for the place.
- Sources: turn back past the first headline. The chosen row is a solid bar; also Refresh and Hide.

Built from ordinary components (backgrounds, rounded corners, opacity and offsets driven by state), not
canvas text. A mini-app may only reach hosts named in `networkHosts`, so a new source means a new build.

## drums

A follow-along drum trainer: a note road in four lanes (hi-hat, snare, tom, cymbal) coming towards a line,
with the kick as a bar right across. Drawn on the canvas about 30 times a second. Click starts (after a
bar's count-in) and stops; stopped, a turn changes the groove; playing, a turn changes the tempo and keeps
your place. Grooves are rows of `x` and `-` in `src/drums.ts`.

Found with the lab app: canvas opacity must be 0 to 1 (255 crashes the glasses), so dim colours here carry
their opacity inside the colour value.

## callpilot

Listens to a call or meeting (glasses or phone microphone) and shows one short, useful thing at a time:
an answer, a question to ask, a point to make, or something to watch. A framed picture on the left says
which kind; the words are on the right; a dim line along the bottom shows what is being heard. A question
that is heard asks the AI straight away; otherwise it offers something after enough new talk, or when the
crown is clicked. Turning the crown pages through an insight and back through earlier ones.

The phone page holds the user's own Anthropic API key (typed there by them, kept in the mini-app's
storage), background notes for the call, the microphone and model choice, the insights and transcript so
far, and a recap that can be copied out. Calls go straight from the phone to api.anthropic.com.
