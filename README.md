<p align="center"><img src="content-studio/mac/icon.svg" width="128" alt="App icon: a watermelon jellyfish floating in space"></p>

# Watermelon Jellyfish

A concept for a white label content studio. One shared engine runs every client, and each client is a living watermelon jellyfish.

Everything below is simulated. The clients are made up, and nothing is posted anywhere.

## See every client at once

Each jellyfish has its own shape. When a piece of content goes out, that client throws sparks. The table shows what was sent, what is waiting for you and what comes next.

![Three watermelon jellyfish float in space, one per client. Each throws sparks when a post is sent, and the table below counts it.](images/overview.gif)

## Open one client

Click a jellyfish to see its parts: the strategy, the report, and each channel with the steps it follows. The schedule covers 14 days.

![A click opens the client Harbour Row. Its report shows pieces sent against the plan, then the Blog steps, then the scored ideas in Strategy.](images/client.gif)

## Approve what matters

Some pieces wait for your yes. Open the list, check the piece, and approve it. It goes out right away.

![The approvals list opens. A held video shows three passed checks and one open. A click on Approve sends it, and the jellyfish throws sparks.](images/approve.gif)

## Add a client

Type a name and choose the channels. A new jellyfish joins the others, with its own empty core.

![The name Moss & Fern is typed into the form. After Add client, a fourth jellyfish appears beside the first three.](images/add.gif)

## Try it

Open [`content-studio/index.html`](content-studio/index.html) in a browser. There is nothing to install.

**Use your own clients.** Put one `.js` file per client in `content-studio/clients/`. Copy the shape of the sample `mk(...)` entries in `index.html`. Then run:

```bash
python3 content-studio/build.py
```

The finished page is `content-studio/dist/studio.html`. Git ignores both folders, so client plans stay on your computer.

**Make the Mac app.** This needs a Mac with Apple's command line tools:

```bash
./content-studio/mac/build.sh
```

The app is saved as `content-studio/dist/Watermelon Jellyfish.app`.
