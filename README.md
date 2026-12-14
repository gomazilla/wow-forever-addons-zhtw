# WoW Forever 插件繁體中文化

給朋友用的 WoW Forever（台服 zhTW 用戶端）插件繁中版，和幾個自己寫的小插件。

| 插件 | 版本 | 下載 |
|---|---|---|
| Journey Together Forever（繁中化） | v3.2.1 | [下載 zip](../../releases/tag/JourneyTogetherForever-v3.2.1-zhtw) |
| AH Snapshot（自製） | v1.3.1 | [下載 zip](../../releases/tag/AHSnapshot-v1.3.1) |

## 自製插件

- **AH Snapshot**：用 Auctionator 全掃拍賣場時記下價格和架上數量，推估賣出量，在遊戲裡用表格看哪些東西好賣。
  附 AHSync 小工具，可以和朋友透過 Google 雲端共用資料夾一起蒐集。需要先裝 Auctionator。
  安裝和用法見 [AHSnapshot/README.md](AHSnapshot/README.md)。

以下「安裝」「注意」是繁中化插件的說明。

## 安裝

1. 到 [Releases](../../releases) 下載對應插件的 `…-zhTW.zip`。
2. 解壓縮到 `World of Warcraft\_forever_\Interface\AddOns\`，覆蓋原本的資料夾。
   解完應該是 `AddOns\JourneyTogetherForever\JourneyTogetherForever.toc`，不要多一層資料夾。
3. 完全重開遊戲（第一次裝要重開，之後更新 `/reload` 即可）。中文用戶端會直接顯示中文。

## 注意

- **CurseForge 更新會把中文化蓋掉。** 用 CurseForge 的話，建議把這個插件的自動更新關掉，等這裡出新版再更新。
- 解壓縮的版本要跟 Releases 上寫的一致；不要只拿 repo 裡的單一檔案去蓋別的版本，會壞。

## 除了翻譯還改了什麼（Journey Together Forever）

- 中文用戶端直接顯示中文（原作者 v3.0 起只留英文、拿掉語言選單，所以沒有切回英文的選項）；介面改用遊戲內建中文字型。
- 修正：中文角色名的第一個字被吃掉，導致邀請送不到（`Core/Util.lua`、`Fellowship/Conflicts.lua`）。
- 地城、首領、地區、調諧任務名稱另外顯示成台服中文名（插件內部比對仍用英文）；NPC 名字在遊戲中遇到後會記下中文。

repo 裡的 `JourneyTogetherForever/` 只放改過的檔案，方便看差異；要安裝請用 Releases 的完整 zip。

## 更新紀錄

- v3.2.1：跟上原作者 v3.2.1（新增各自步調玩法、旅團之友、不等暫離隊友的投票、團體照場景與姿勢、任務詳細頁等內容的翻譯）；營火問答 500 題題目與答案中文化，並修正台服用戶端抽不到所在地區題目。
- v3.1.0：跟上原作者 v3.1.0（新增營火小遊戲、團隊副本、地城縮寫等大量新內容的翻譯）。
- v2.1.0：地城、首領、地區、任務名稱中文化。
- v2.0.0：跟上原作者 v2.0.0（新增獨自冒險等新功能的翻譯），並修正幾句被舊譯文蓋掉的說明。
- v1.10.0：跟上原作者 v1.10.0。
- v1.9.0：跟上原作者 v1.9.0。
- v1.8.0：第一版公開。

## 授權與來源

各插件版權屬原作者，依原授權轉發；每個插件資料夾內附原作者的 LICENSE。

- Journey Together Forever — Vaderstrom，MIT 授權，[CurseForge](https://www.curseforge.com/projects/1773988)
