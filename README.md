# WakaTime for Tern

A widget for [Tern](https://github.com/stencil-hq/tern)'s widget bar that shows
how long you coded today, according to [WakaTime](https://wakatime.com).

![The widget and its card](docs/card.png)

Rest the pointer on it for a card with the state of the connection, when
activity was last sent, and today's time by project and by editor. The widget
turns red when something is wrong, and the card says what.

The widget only displays your time. To record it, you need a
[WakaTime plugin](https://wakatime.com/plugins) for your editor or coding agent.

For [omp](https://omp.sh), which isn't listed there, use the community extension
[waka-pi](https://github.com/mbayue/waka-pi): `omp install waka-pi`.

## Requirements

- Tern
- `wakatime-cli`, on your `PATH` or in `~/.wakatime`, where many WakaTime
  plugins install it
- Your [API key](https://wakatime.com/api-key) in `~/.wakatime.cfg`:

  ```ini
  [settings]
  api_key = your-api-key
  ```

Tested on Windows x64 only. It looks for `wakatime-cli` on macOS and Linux too,
but hasn't been tried there yet.

## Install

```sh
tern plugin install github.com/Yasser5711/tern-wakatime
```

Then open the palette, choose **Edit widgets…** and add **WakaTime**.

## Good to know

- The total refreshes every 5 minutes, or when you click **Refresh** in the
  card. WakaTime itself takes a few minutes to count new activity.
- The plugin never reads your API key. It runs `wakatime-cli --today`, which
  does.
- "Last sent" covers every WakaTime plugin on the machine, not only one editor.
- If you set `WAKATIME_HOME`, it is used in place of your home directory.

| The card says | What to do |
| --- | --- |
| WakaTime isn't installed | Install any [WakaTime plugin](https://wakatime.com/plugins), or put `wakatime-cli` on your `PATH` |
| API key missing or refused | Check `api_key` in `~/.wakatime.cfg` |
| Can't reach WakaTime | Check your connection; the widget tries again by itself |

The widget is in English and French, following Tern's language.

## License

[MIT](LICENSE). This is an unofficial project, not affiliated with WakaTime.
