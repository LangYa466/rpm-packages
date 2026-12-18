# rpm-packages

自行維護的 dnf 套件源，給 Fedora / Nobara / RHEL 系發行版使用。

| 套件 | 上游 | 架構 |
|---|---|---|
| `lyrune` | [amtoaer/lyrune](https://github.com/amtoaer/lyrune) | x86_64, aarch64 |
| `ghostty` | [ghostty-org/ghostty](https://github.com/ghostty-org/ghostty) | x86_64, aarch64（Fedora 44 起） |

## 安裝

```bash
sudo curl -fsSL -o /etc/yum.repos.d/langya466.repo https://langya466.github.io/rpm-packages/langya466.repo
sudo dnf install lyrune ghostty
```

首次使用時 dnf 會詢問是否匯入金鑰，指紋應為：

```
39E3 6196 1F81 D178 0AD0  FABC 435C 3A4D 287E 32EC
```

## 運作方式

- GitHub Actions 每小時檢查一次上游最新 release，有新版本才會更新 `packages/*.json` 並 commit。
- 上游提供的 RPM 沒有簽章：workflow 下載後比對 manifest `upstream` 內的 sha256，用本 repo 的金鑰簽章，再上傳到本倉庫的 GitHub Release `<name>-<version>`。
- 每個 RPM 和 `repomd.xml` 都有簽章（`gpgcheck=1`、`repo_gpgcheck=1`），Nobara Updater 這類強制檢查套件簽章的工具也能更新。
- repodata 發佈在 GitHub Pages：<https://langya466.github.io/rpm-packages/>
- 本 repo 的 `priority=90` 高於預設的 99，同名套件（例如 Terra 的 `ghostty`）一律從這裡安裝。

### 從原始碼建置的套件

有 `packages/<name>.spec` 的套件（目前是 `ghostty`）上游沒有提供 RPM：

- 追蹤上游最新的 `vX.Y.Z` tag，且 spec 的 `Source0` 已經能下載時才更新。
- 在 `fedora:44` 容器內分別建置 x86_64 / aarch64，Zig 使用原始碼 `build.zig.zon` 指定的官方版本；Ghostty 原始碼另外以 minisign 驗證簽章。
- 建好的 RPM 簽章後上傳到本倉庫的 GitHub Release `<name>-<version>-<release>`，再寫入 manifest 的 `assets`。
- 只改 spec 而上游版本沒變時：把 manifest 的 `release` 加 1、`assets` 改成 `[]` 再 push，就會重新建置。

## 新增套件

在 `packages/` 新增 `<name>.json`，上游需在 GitHub Release 提供 `.rpm`：

```json
{
  "repo": "owner/name",
  "asset_regex": "-linux-(amd64|arm64)\\.rpm$",
  "tag": "",
  "assets": []
}
```

push 到 `main` 後 workflow 會自動填入最新版本並發佈。本機測試：

```bash
scripts/update.sh && scripts/build.sh   # 輸出在 site/
scripts/fetch-rpm.sh lyrune             # 下載上游 RPM 到 out/lyrune/
scripts/build-rpm.sh ghostty            # 需在 Fedora 內以 root 執行，輸出在 out/ghostty/
```
