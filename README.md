Personal Homebrew tap.

| Package | Install | What it is |
| --- | --- | --- |
| [portia](https://portia.sh) | `brew install sanketsaurav/tap/portia` | Local, web-based code review built for AI coding agents |
| Portia.app | `brew install --cask sanketsaurav/tap/portia` | macOS desktop shell for the same UI |
| [museletter](https://github.com/sanketsaurav/museletter) | `brew install sanketsaurav/tap/museletter` | Headless, agent-first newsletter engine using SQLite and Amazon SES |

Exception: `Formula/spur.rb` builds from source over SSH until spur's next
release replaces it with a prebuilt binary.

## dl.sanketsaurav.com

Command line tools are also installable without Homebrew:

```sh
curl -fsSL https://dl.sanketsaurav.com/<project>/install.sh | sh
```

The installer, the server and the shared release workflow live in [dl/](dl/).
