# useless-lab

少し不便で、仕組みを観察すると面白いアプリを置くリポジトリです。

## 結果整合性電卓

計算したのに表示が変わらない。消したはずの結果が戻ってくる。東京・大阪・名古屋にあるレプリカの同期と読み取りを通して、分散システムの結果整合性を体験する電卓です。

自動モードで値が伝わる様子を眺めたり、手動モードで同期と読み取りの順番を変えたりできます。すべてブラウザ内のシミュレーションで、拠点間の実際の通信はありません。

- [開発・ビルド・デプロイ](apps/eventual-calculator/README.md)
- [アプリの仕様](apps/eventual-calculator/spec/README.md)

ライセンス: [MIT](LICENSE)

## 共通の開発設定

Vite と Playwright の設定は各アプリに置き、共通部分を `scripts/vite-config.mjs` と `scripts/playwright-config.mjs` から読み込みます。各アプリの設定ファイルの URL を渡すことで、起動するディレクトリによらずアプリのルートとスモークテストの場所を決定します。共通設定が読み込む `vite` と `@playwright/test` は、ルートの `devDependencies` で1つのバージョンに固定しています。
