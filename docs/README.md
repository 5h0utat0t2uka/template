# Frontend Template with Nix  
Template for setting up a development environment for front-end projects using direnv, flake.nix, and pnpm.  
This template includes basic security measures:  
- [Dependabot](https://docs.github.com/ja/code-security/tutorials/secure-your-dependencies/dependabot-quickstart-guide) for dependency auto updates  
- [GitHub Copilot](https://github.com/features/copilot) for code review with AI (optional)
- [OSV-Scanner](https://github.com/google/osv-scanner) for existing vulnerability scanning  
- [semgrep](https://github.com/semgrep/semgrep) for static application security testing
- [zizmor](https://github.com/zizmorcore/zizmor) for GitHub Actions static analysis  
- [Betterleaks](https://github.com/betterleaks/betterleaks) for secret scanning  
- [SOPS](https://github.com/getsops/sops) for secret encryption  

# Requirements  
- **Nix with flakes enabled**  
  If you have not installed Nix yet:  
  Install via [Determinate Nix installer](https://github.com/DeterminateSystems/nix-installer) or [Official Nix installer](https://github.com/NixOS/nix-installer)  

- **`gh` authentication**  
  If you have not authenticated `gh` yet:  
  ``` nix
  # Check authentication status 
  nix shell nixpkgs#gh -c gh auth status  

  # Run the following command to login
  nix shell nixpkgs#gh -c gh auth login  
  ```


## 1. リポジトリを作成
クローン先の親ディレクトリに移動  
``` sh
cd path/to/parent-directory
```

以下のコマンドでリポジトリを作成  
``` sh
nix run github:5h0utat0t2uka/template#create-project -- OWNER REPO VISIBILITY COPILOT_REVIEW
```

引数の内容は下記  

| Argument | Required | Default | Description |
|:---|:---|:---|:---|
| `OWNER`          | required | -        | GitHub のユーザー名もしくは組織名 |
| `REPO`           | required | -        | GitHub のリポジトリ名 |
| `VISIBILITY`     | optional | `public` | GitHub の可視性を `public`, `private`, `internal` のいずれかで指定 |
| `COPILOT_REVIEW` | optional | `false`  | GitHub Copilot のレビュー可否を `true`もしくは`false` で指定 |

> [!TIP]
> スクリプトの内容は [`nix/create-project.nix`](../nix/create-project.nix)

## 2. プロジェクトの設定
``` sh
cd REPO
```

- [`pnpm-workspace.yaml`](../pnpm-workspace.yaml) の内容をプロジェクトに合わせて変更  
- Dependabotの設定  
  - [`.github/dependabot.yml`](../.github/dependabot.yml.template) の `assignees`を変更  
  - PRラベルを作成:  
  ``` sh
  gh label create "dependencies" --color "#C7C7C7" 
  gh label create "github-actions" --color "#474747" 
  gh label create "npm" --color "#CC3534" 
  gh label create "nix" --color "#4D6FB7" 
  ```

テンプレートの Dependabot, CI の設定内容は下記  

| File | Schedule | Description | Auto merge |
|:---|:---|:---|:---|
| [`dependabot.yml`](../.github/dependabot.yml.templrte) | 毎週日曜日の AM 04:00 | GitHub Actions, npm, flake.lock のバージョンを更新してPR作成 | 未設定 |
| [`ci.yml`](../.github/workflows/ci.yml) | `main` ブランチへのPR | OSV で `pnpm-lock.yaml` の依存関係をスキャン。別のジョブで `pnpm install --frozen-lockfile`、プロジェクトの lint（定義時）、`pnpm build` を順に実行 | 未設定 |

[justfile](../justfile) に定義したコマンドの内容は下記  

| Command | Description |
|:---|:---|
| `just dev` | SOPS で `.enc.env` を復号し、環境変数を渡して `pnpm dev` を実行する |
| `just runtime` | `package.json` の指定に従って `nix/runtimes.lock.json` を再生成する |
| `just prek` | Git が追跡する全ファイルを対象に、各フックを実行する |

[`git commit` と `just prek` は同じフック設定を使う](../nix/pre-commit.nix)。各フックのファイル種別とパスの条件はどちらにも適用される。

- `git commit` はステージした変更ファイルを検査する。一部だけをステージした場合も、コミットに含まれるファイルの内容全体を検査する。
- `just prek` は追跡中の全ファイルを検査する。未ステージの変更を含む作業ツリーの内容が対象で、未追跡ファイルや過去のコミットは含まれない。

## 3. 開発環境の読み込み

[direnv](https://direnv.net/docs/hook.html) のシェル連携を設定し、初回は [`.envrc`](../.envrc) の内容を確認してから許可する。

```sh
direnv allow
```

[`nix/runtimes.lock.json`](../nix/runtimes.lock.json) はテンプレートに含まれる。`.envrc` はファイルの変更を監視して開発環境を読み込む。ロックファイルの自動更新は行わない。

## 4. Node.js・pnpm のバージョン変更時のみ

[`package.json`](../package.json) の `devEngines.runtime.version` または `devEngines.packageManager.version` を変更したら、次のコマンドでロックファイルを再生成する。

```sh
just runtime
```

バージョン不一致で開発環境を読み込めず `just` が使えない場合は、同じ処理を `nix run .#update-runtimes` で実行できる。
差分を確認し、`package.json` と `nix/runtimes.lock.json` を一緒にコミットする。

## 5. スキャフォールド
各フレームワークはディレクトリ内に既存のファイルがある場合停止するため、プロジェクト内に一時ディレクトリを作成し、その直下に元のプロジェクト名で生成する  
その後、生成された内容を調整して元のプロジェクトに取り込む  
``` sh
nix run .#scaffold-app -- vite
nix run .#scaffold-app -- next
nix run .#scaffold-app -- astro
nix run .#scaffold-app -- tanstack
```

Next.js は標準の対話で構成を選択し、生成先の一時ディレクトリ内で依存もインストールする。各項目を選ぶには `No, customize settings` を選択し、Tailwind CSS の質問には `No` を選択する。

既存の`package.json` に関しては、フレームワークの依存関係などを取り込みつつ `engines`, `devEngines` の内容は保持し、`pnpm-workspace.yaml`, `.gitignore` は両方の内容を統合して、元のプロジェクトで依存インストールとビルドを確認してから、一時ディレクトリは手動で削除する  

> [!TIP]
> 一時ディレクトリは `.scaffold.XXXXXX/template` のような名前で作成  
> スクリプトの内容は [`nix/scaffold-app.nix`](../nix/scaffold-app.nix)  

### 開発サーバーの起動

`package.json` に `dev` スクリプトを取り込んだら、[`.sops.yaml`](../.sops.yaml) の age 公開鍵を確認し、[`.env.example`](../.env.example) の手順で `.enc.env` を作成する。
対応する秘密鍵を使える環境で `just dev` を実行すると、復号したファイルをディスクに書き出さずに起動できる。
Git には暗号化済みの `.enc.env` をコミットする。

## 6. リモートに反映
- `dev`にコミットしてプッシュ  
``` sh
git add .
git commit -m "setup project"
git push -u origin dev
```

- PR作成後`main`にマージ  
``` sh
gh pr create --base main --head dev --fill
gh pr checks --watch
gh pr merge --squash --delete-branch
```

- ローカルをリモートの`main`に揃える  
``` sh
git switch main
git pull --ff-only --prune origin main
git fetch --prune origin
```

``` sh
git switch -c <branch-name> origin/main
```
