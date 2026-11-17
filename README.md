<p align="center">
  <img src="docs/banner.png" alt="moodboard maker" width="100%">
</p>

<p align="center">
  <i>a tiny mac ritual for turning a pile of photos into a moodboard</i>
</p>

<br>

<p align="center">
  <img src="docs/masonry.png" width="31%" alt="slow mornings · masonry layout">
  &nbsp;
  <img src="docs/hero.png" width="31%" alt="soft season · hero layout">
  &nbsp;
  <img src="docs/scrapbook.png" width="31%" alt="golden hour · scrapbook layout">
</p>

<p align="center">
  <sub>masonry &nbsp;·&nbsp; hero &nbsp;·&nbsp; scrapbook</sub>
</p>

<br>

## ☁︎ &nbsp;how it feels

select a few photos in Finder, press <kbd>⌃</kbd> <kbd>⇧</kbd> <kbd>M</kbd>, and a little window opens with your board.
shuffle it until it feels right, give it a name, then keep it or let it go.

- **three layouts:** masonry, hero, and scrapbook (polaroids with washi tape)
- **four paper tones:** <code>oat</code> · <code>blush</code> · <code>sage</code> · <code>mocha</code>
- **a colour palette** pulled from your photos, with hex codes
- **name your board** with whatever you like: *slow mornings*, *paris '25*, *bedroom ideas*
- saves a crisp 2400 × 3000 png, the same 4:5 size as an instagram portrait post

<br>

## ✿ &nbsp;keys

| | |
|:--|:--|
| <kbd>space</kbd> | shuffle the layout |
| <kbd>t</kbd> | change the paper tone |
| *click the title* | rename your board |
| <kbd>⌘</kbd> <kbd>S</kbd> | save ♡ |
| <kbd>esc</kbd> | discard |

<br>

## ☕︎ &nbsp;install

```sh
git clone https://github.com/tejuaee/moodboard-maker.git
cd moodboard-maker
./install.sh
```

you'll need the Xcode command line tools for `swiftc` (`xcode-select --install`).
the installer builds `~/Applications/Moodboard.app`, adds a **Make Moodboard** Quick Action to Finder and binds it to <kbd>⌃</kbd> <kbd>⇧</kbd> <kbd>M</kbd>.

<details>
<summary><b>shortcut not responding?</b></summary>
<br>

open *System Settings → Keyboard → Keyboard Shortcuts → Services → Pictures* and make sure **Make Moodboard** is ticked with ⌃⇧M.
you can always right-click your photos → *Quick Actions* → *Make Moodboard* too.

the first time, macOS may ask if Moodboard can read your Desktop or Downloads. say yes ♡
</details>

<details>
<summary><b>from the terminal</b></summary>
<br>

```sh
./build/Moodboard --title "slow mornings" --out board.png photos/*.jpg

# pick a layout / tone
LAYOUT=scrapbook TONE=sage ./build/Moodboard --out board.png photos/*.jpg
```
</details>

<details>
<summary><b>uninstall</b></summary>
<br>

```sh
./uninstall.sh
```
</details>

<br>

<p align="center">
  <sub>two swift files · no dependencies · made for fun ♡</sub>
</p>
