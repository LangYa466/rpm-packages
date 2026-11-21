# rpm-packages

自行維護的 dnf 套件源，給 Fedora / Nobara / RHEL 系發行版使用。

| 套件 | 上游 | 架構 |
|---|---|---|
| `lyrune` | [amtoaer/lyrune](https://github.com/amtoaer/lyrune) | x86_64, aarch64 |

## 安裝

```bash
sudo curl -fsSL -o /etc/yum.repos.d/langya466.repo https://langya466.github.io/rpm-packages/langya466.repo
sudo dnf install lyrune
```

首次使用時 dnf 會詢問是否匯入金鑰，指紋應為：

```
39E3 6196 1F81 D178 0AD0  FABC 435C 3A4D 287E 32EC
```

## 運作方式

- GitHub Actions 每小時檢查一次上游最新 release，有新版本才會更新 `packages/*.json` 並 commit。
- RPM 檔案不放在本倉庫，repodata 的 `xml:base` 直接指向上游 GitHub Release 的原始檔案。
- 上游 RPM 沒有簽章，因此改為簽署 `repomd.xml`（`repo_gpgcheck=1`）；repodata 內固定了每個 RPM 的 sha256，dnf 下載後會比對。
- repodata 發佈在 GitHub Pages：<https://langya466.github.io/rpm-packages/>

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
```
