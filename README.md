# useless-lab

少し不便で、仕組みを観察すると面白いアプリを置くリポジトリです。

## 結果整合性電卓

計算したのに表示が変わらない。消したはずの結果が戻ってくる。東京・大阪・名古屋にあるレプリカの同期と読み取りを通して、分散システムの結果整合性を体験する電卓です。

自動モードで値が伝わる様子を眺めたり、手動モードで同期と読み取りの順番を変えたりできます。すべてブラウザ内のシミュレーションで、拠点間の実際の通信はありません。

- [開発・ビルド・デプロイ](apps/eventual-calculator/README.md)
- [アプリの仕様](apps/eventual-calculator/spec/README.md)

## コラッツプログレスバー

進捗は「100 ÷ 現在の値」%。偶数なら倍に進み、奇数ならおよそ3分の1に戻ります。タスクの大きさを選ぶと、コラッツ数列に沿ってバーが行ったり来たりしながら 100% を目指します。

どの大きさでも必ず 100% に届くかは、まだ誰も証明していません。

- [開発・ビルド・デプロイ](apps/collatz-progress/README.md)
- [アプリの仕様](apps/collatz-progress/spec/README.md)

ライセンス: [MIT](LICENSE)

## 共通の開発設定

Vite と Playwright の設定は各アプリに置き、共通部分を `scripts/vite-config.mjs` と `scripts/playwright-config.mjs` から読み込みます。各アプリの設定ファイルの URL を渡すことで、起動するディレクトリによらずアプリのルートとスモークテストの場所を決定します。共通設定が読み込む `vite` と `@playwright/test` は、ルートの `devDependencies` で1つのバージョンに固定しています。

CI は全アプリを検証し、CD は `.github/workflows/ci.yml` の `preview` / `deploy` のアプリマトリクスごとに、検証済みのビルドを配信します。アプリを追加するときは、両方のマトリクスにアプリ名（`app`）と PR コメントの表示名（`label`）を追加してください。

## Nix での開発（任意）

Flakes が有効な Nix を使う場合は、リポジトリのルートで `nix develop` を実行します。Linux（x86_64・aarch64）と macOS（Apple Silicon）の通常シェルには Node.js、npm、Git、elan、Java 21、TLC が入ります。依存関係のインストールは自動では行いません。

### NixOS でのビルドとスモークテスト

Linux では通常シェルの代わりに `nix develop .#fhs` を選べます。npm のインストール時にもネイティブ実行ファイルが動くため、NixOS では初回からこちらを使います。ホストの nix-ld は不要です。Bubblewrap がユーザー名前空間を作成できる環境が必要です。

```sh
nix develop .#fhs
npm ci
npx playwright install chromium
npm run format:check
npm test
npm run build
npm run test:smoke --workspaces --if-present
npm run workers:validate --workspaces --if-present
```

### 仕様の検証

どちらのシェルでも、ルートから以下を実行できます。Lean と Lake は初回に elan が `lean-toolchain` の指定に従って取得します。Mathlib などの依存関係には既存の `lake-manifest.json` を使います。

```sh
(cd apps/collatz-progress/spec/lean && lake exe cache get && lake build)
(cd apps/eventual-calculator/spec && tlc -config Calculator.cfg Calculator.tla)
```

### バージョンの更新

Node.js は `.node-version` と同じメジャーで、指定値以上のバージョンを使います。具体的なバージョンは `flake.lock` が固定する nixpkgs によって決まり、CI とパッチ・マイナーバージョンが異なる場合があります。更新時は `nix flake update nixpkgs` を実行し、変更した `flake.lock` をコミットします。

TLC の更新時は `flake.nix` と `.github/workflows/ci.yml` の取得先を揃え、共通の `tools/tla2tools.sha256` を更新します。
