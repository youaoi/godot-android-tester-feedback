# Tester guide template

English | [日本語](README.ja.md)

A one-page picture that shows your testers how to send feedback. Put a screenshot of your game in it and send it with your test invitation.
It is 1080 x 2340 pixels, so it fills one phone screen.

<img src="tester-guide.en.png" width="360" alt="Example of the tester guide: take a screenshot, circle the problem, sign in with Google, write a comment and send it">

## Before you start

- Copy this folder. Work in the copy, and keep the `.gdignore` file if the copy is inside a Godot project.
- Take a screenshot of your game, landscape or portrait. Use one without names, email addresses, messages or other personal data.
- Note the texts that you set on the `AndroidTesterFeedback` node, and the name of the button in your game that calls `open()`.

## Make it with an AI coding agent

Use an agent that can edit files and run commands on your computer. Put your screenshot in the copied folder, fill in the first lines, and paste this:

```text
Make a picture that shows my Android testers how to send feedback.

Folder: (path of the copied tester-guide folder)
Screenshot: (file name in that folder)
Game name: (name)
Example problem: (what to circle, and a short comment about it)
Button in the game that opens the feedback screen: (its text)
Texts of the drawing screen: Circle the problem / Undo / Clear / Cancel / Next
Language: English

1. Read README.md, guide.en.html and guide.js in the folder.
2. Look at the screenshot. If it shows a name, an email address, a message or other personal data, stop and tell me.
3. In guide.en.html, change only SETTINGS. Set the circle so that it surrounds the example problem.
   For another language, copy guide.en.html to guide.<language code>.html and translate all of its text.
   Use the texts that Firebase's form shows in that language, if you know them.
4. Run ./render.sh en (or your language code). If that is not possible, use a Chromium-based browser in headless mode
   with a window of 1080 x 2340.
5. Open the PNG and check it: the circle is in the right place, no text is cut off, there is no red bar at the top,
   and the texts of the drawing screen are the ones above. Correct it and render again until all of this is true.
6. Do not redraw the picture with an image generator. Do not upload the screenshot anywhere.
7. Tell me the path of the PNG.
```

An AI service may receive the screenshot when the agent looks at it. Check the service's terms if your game is not public yet.

## Make it by hand

1. Open `guide.en.html` in a text editor and change `SETTINGS` at the top.

   | Setting | Meaning |
   | --- | --- |
   | `subtitle` | The line below the title. |
   | `screenshot` | File name of your screenshot. |
   | `circle` | Center (`x`, `y`) and size (`width`, `height`) of the red circle, in percent of the screenshot. |
   | `comment` | The example comment. |
   | `openButton` | The button in your game that calls `open()`. |
   | `labels` | The texts of the drawing screen. Use the same ones as on the node. |
   | `accent`, `pen` | The same colors as on the node. |

2. Open the file in Chrome or Edge and check it. A red bar at the top tells you if the screenshot is missing or the text is too long.
3. Make the PNG on macOS or Linux:

   ```sh
   ./render.sh en
   ```

   Set `CHROME` to your browser's program if the script does not find it.
   On Windows, open the browser's developer tools, right-click `<body>` in the Elements panel and
   choose "Capture node screenshot".

## Check before you send it

- The steps match your build. Turn `detect_screenshots` off and step 1 no longer applies: tell testers to press your button instead.
- Automatic detection needs Android 14 or later and the hardware buttons. The guide sends everyone else to the button in your game.
- Try the steps once on a real device.

The game in the example does not exist. Everything in this folder has the same MIT license as the add-on.
