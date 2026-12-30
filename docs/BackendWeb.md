# ブラウザSDKの接続テスト

アカウント登録とSDK入手を終えた人向けの、3つの独立した接続テストです。どれからでも始められます。ゴールは **BookDemoの最初のBlockを、管理画面で同じ試験番号とともに見つけること** です。

| 試すサービス | SDKで行う操作 | 確認先 |
| --- | --- | --- |
| [① Supabase](#supabase) | 匿名ログイン → 1行追加 | Table Editor |
| [② Firebase](#firebase) | 匿名ログイン → 1文書追加 | Cloud Firestoreのデータ |
| [③ PlayFab](#playfab) | テストプレイヤーでログイン → 1イベント記録 | PlayStream / Data Explorer |

## SupabaseとFirebaseを比較する最短手順

1. [試験ページ](../tools/backend-trial/index.html)をFinderからブラウザで開きます。ファイルから開けない場合は、リポジトリ直下で `python3 -m http.server 8765 --bind 127.0.0.1 --directory tools/backend-trial` を実行し、[試験ページ](http://127.0.0.1:8765/) を開きます。
2. 下の[Supabase](#supabase)の手順1〜3（匿名認証・SQL）と[Firebase](#firebase)の手順1〜3（匿名認証・Firestoreルール）をテスト用の空プロジェクトで行います。HTMLの編集は不要です。
3. 初期の架空データか、共通手順1で取り出したJSONを使います。各社の公開設定値をページに入力し、まずSupabase、次にFirebaseの送信ボタンを押します。SDKは各ボタンを押したときにCDNから読み込みます。キーはチャットに貼らないでください。
4. 同じrun_idと2つのIDが両方の管理画面で一致するか確認します。画面を更新すると別の匿名利用者になります。再試験は「新しいサンプル」で番号を変えてください。
5. 終了時はタブを閉じ、サーバーを使った場合はCtrl+Cで停止します。匿名利用者はサービス側に残るので、不要になった試験データとともに削除します。

## 今回の範囲

Godotで発生したイベントを、手動で一度だけブラウザのJavaScript SDKに渡します。これでゲーム内の取得、外部認証、書き込み、受信結果を切り分けられます。Godotネイティブ版からの自動送信、モバイルSDK、再送処理は別の試験です。

使うのは **JavaScriptのブラウザ版** です。Unity用、Android用、Admin用を入手していた場合も、この試験では下記のWeb版を使ってください。入手済みの対応ファイルを使う場合は各URLをローカルの相対パスに置き換えます。npmのソース一式はそのままscriptタグに指定できません。

テスト専用の空のプロジェクト・タイトルを使ってください。実ユーザーの回答やA01の素材は使いません。管理者キー、サービスアカウント、Developer Secret Keyをクライアントに置かないでください。試行ごとにアカウントやイベントが増える場合があります。

## 共通手順1　Godotから1件取り出す

1. [NovelicaGameData](GameData.md) がある作業版をコピーしてGodot 4.6.1で開きます。公開タグ alpha.13 にはまだ含まれません。
2. `Examples/BookDemo.tscn` を開き、ルートの **Autoplay** をオンにします。ルート直下に通常の **Node** を追加し、名前を `Probe` にします。
3. Probeに次のGDScriptを付け、**現在のシーンを実行**（F6）します。GameDataノードはコードで作るので、手動追加は不要です。

```gdscript
extends Node
const Data = preload("res://Runtime/Godot/Game/GameData.gd")

func _ready() -> void:
    var source := Data.new()
    source.enabled = true
    source.event_ready.connect(_receive.bind(source))
    get_parent().add_child.call_deferred(source)

func _receive(record: Dictionary, source: Data) -> void:
    if record.event != "block_started":
        return
    source.enabled = false
    print(JSON.stringify({
        "run_id": "test-" + str(record.unix_ms),
        "event": record.event,
        "segment_id": record.details.segment_id,
        "block_id": record.details.block_id
    }))
```

4. Outputから次の形の1行だけをコピーします。3社で同じJSONを使います。出力がないときはProbeの親がBookか、Autoplayがオンか確認します。SDKだけを先に試すなら以下の架空データでも進められます。

```json
{"run_id":"test-123","event":"block_started","segment_id":"demo01","block_id":"demo02"}
```

## 共通手順2　送信用ページを用意する

GodotやGitの外に空フォルダを作り、次を `index.html` としてUTF-8で保存します。3社のコードを同時に貼らず、試す会社のコードを1つだけ末尾に追加してください。各社の接続先もその中に書きます。

```html
<!doctype html>
<meta charset="utf-8">
<title>NOVELICA SDK test</title>
<textarea id="json" rows="6" cols="70" placeholder="GodotのJSONを貼る"></textarea>
<button id="send" disabled>1件送信</button>
<pre id="status">SDK読込中</pre>
<script>
function setup(sendRecord) {
  const button = document.querySelector("#send");
  const status = document.querySelector("#status");
  status.textContent = "送信待ち";
  button.disabled = false;
  button.onclick = async () => {
    button.disabled = true;
    try {
      const data = JSON.parse(document.querySelector("#json").value);
      const {run_id, event, segment_id, block_id} = data;
      if (event !== "block_started" ||
          ![run_id, segment_id, block_id].every(v =>
            typeof v === "string" && /^[a-zA-Z0-9_-]{1,96}$/.test(v))) {
        throw Error("試験用の4項目を確認してください");
      }
      status.textContent = "送信中";
      const id = await sendRecord({run_id, event, segment_id, block_id});
      status.textContent = "受付成功 " + run_id + " / " + id;
    } catch (e) {
      status.textContent = "失敗 " + (e.code || "") + " " + (e.message || e.errorMessage || e.error || "");
      button.disabled = false;
    }
  };
}
</script>
```

ターミナルでこの空フォルダに移動し、次を実行します。Python 3を使います。

```sh
python3 -m http.server 8765 --bind 127.0.0.1
```

[ローカルの試験ページ](http://127.0.0.1:8765/)を開きます。以下でHTMLを変更したら、保存してページを再読み込みします。**送信待ち**になったらJSONを貼って **1件送信** を押します。成功後は再読み込みするまでボタンが無効です。読込中のままなら開発者ツールのConsoleでSDKの読み込みエラーを確認します。

<a id="supabase"></a>
## ① Supabase

1. Dashboardでテストプロジェクトを開き、**Connect** または **Project Settings → API Keys** からProject URLとPublishable key（`sb_publishable_…`）を控えます。Data APIが有効で、publicが公開対象であることを確認します。
2. **Authentication → Sign In / Providers** で匿名サインインを有効にして保存します。以下はCAPTCHAが必須でない試験環境用です。
3. **SQL Editor → New query** で次を一度実行します。匿名でログインした利用者はauthenticatedロールです。自分のIDで追加する権限だけを与えます。

```sql
create table public.novelica_trial (
  owner_id uuid not null default auth.uid(),
  run_id text not null,
  event text not null check (event = 'block_started'),
  segment_id text not null,
  block_id text not null,
  created_at timestamptz not null default now(),
  primary key (owner_id, run_id)
);
alter table public.novelica_trial enable row level security;
revoke all on public.novelica_trial from public, anon, authenticated;
grant insert (run_id, event, segment_id, block_id)
  on public.novelica_trial to authenticated;
create policy trial_insert on public.novelica_trial
  for insert to authenticated with check (owner_id = auth.uid());
```

4. HTML末尾に追加し、URLと公開キーを置き換えます。

```html
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2"></script>
<script>
const db = supabase.createClient("https://PROJECT_REF.supabase.co", "PUBLISHABLE_KEY");
setup(async record => {
  const session = await db.auth.getSession();
  if (session.error) throw session.error;
  if (!session.data.session) {
    const login = await db.auth.signInAnonymously();
    if (login.error) throw login.error;
  }
  const {error} = await db.from("novelica_trial").insert(record);
  if (error) throw error;
  return "novelica_trial";
});
</script>
```

5. 送信後、**Table Editor → public → novelica_trial** を更新します。run_idで絞り、4項目とowner_id、created_atを確認します。クライアントには読取権限がないため、insertにselectを追加しません。

**失敗時**　42501はログイン結果、GRANT、RLSを確認します。23505は同じ利用者が同じ試験番号を登録済みです。まず既存行を確認します。

公式資料　[JavaScript SDK](https://supabase.com/docs/reference/javascript/installing)・[匿名認証](https://supabase.com/docs/guides/auth/auth-anonymous)・[RLS](https://supabase.com/docs/guides/database/postgres/row-level-security)

<a id="firebase"></a>
## ② Firebase

1. Firebase Consoleのプロジェクト設定でWebアプリ（`</>`）を登録し、SDK設定の `firebaseConfig` を控えます。
2. **Authentication → Sign-in method** で **Anonymous** を有効化します。
3. **Firestore Database → Create database** で標準の `(default)` データベースを作成し、本番モードで開始します。以下は空の試験プロジェクト専用です。**Rules** に貼り付けて **Publish** します。既存作品のルールは上書きしないでください。

```text
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /trial_users/{uid}/novelica_trial/{run} {
      allow create: if request.auth != null && request.auth.uid == uid
        && request.resource.data.keys().hasOnly(['run_id','event','segment_id','block_id'])
        && request.resource.data.run_id == run
        && request.resource.data.event == 'block_started'
        && request.resource.data.segment_id is string
        && request.resource.data.block_id is string;
    }
  }
}
```

4. HTML末尾に追加します。`config` は自分のWebアプリの設定に差し替えます。SDKの版を変える場合は3行とも同じ版にします。

```html
<script type="module">
import {initializeApp} from "https://www.gstatic.com/firebasejs/11.10.0/firebase-app.js";
import {getAuth, signInAnonymously} from "https://www.gstatic.com/firebasejs/11.10.0/firebase-auth.js";
import {getFirestore, doc, setDoc} from "https://www.gstatic.com/firebasejs/11.10.0/firebase-firestore.js";
const config = {apiKey:"WEB_API_KEY", projectId:"PROJECT_ID", appId:"APP_ID"};
const app = initializeApp(config);
const auth = getAuth(app);
const db = getFirestore(app);
setup(async record => {
  await auth.authStateReady();
  const user = auth.currentUser || (await signInAnonymously(auth)).user;
  const ref = doc(db, "trial_users", user.uid, "novelica_trial", record.run_id);
  await setDoc(ref, record);
  return ref.path;
});
</script>
```

5. 送信後、**Firestore Database → Data** で画面に返ったパスを開きます。親の利用者文書は未作成のため斜体で表示されることがあります。末尾のrun_idの文書で4項目を確認します。今回の確認先はFirestoreです。Analyticsへの送信は含みません。

**失敗時**　`auth/operation-not-allowed` は匿名認証、`permission-denied` はルール、プロジェクトID、同じ文書の有無を確認します。作成だけを許可したため、同じ利用者の同じrun_idへの再送は拒否されます。

公式資料　[Web SDK](https://firebase.google.com/docs/web/setup)・[匿名認証](https://firebase.google.com/docs/auth/web/anonymous-auth)・[書き込み](https://firebase.google.com/docs/firestore/manage-data/add-data)・[ルール](https://firebase.google.com/docs/firestore/security/rules-fields)

<a id="playfab"></a>
## ③ PlayFab

1. Game Managerで試験タイトルを開き、**Title ID** を控えます。Studio IDやSecret Keyは使いません。
2. 新しいタイトルではCustom IDによるクライアントからのプレイヤー自動作成は標準で制限されています。以下は**隔離した開発タイトル限定**です。**Settings → API Features** で匿名ログインによる新規プレイヤー作成を禁止するチェックを一時的に外して保存します。設定変更が許されない場合は、開発者がサーバー側で作成済みの試験用Custom IDを使い、下の `const id = ...` を `const id = "発行済みの試験用Custom ID";` に置き換えてCreateAccountをfalseにします。
3. HTML末尾に追加します。TITLE_IDを置き換えます。初回は試験用のランダムなCustom IDを生成し、同じタブ内だけで再利用します。

```html
<script src="https://download.playfab.com/PlayFabClientApi.js"></script>
<script>
const title = "TITLE_ID";
PlayFab.settings.titleId = title;
function invoke(method, request) {
  return new Promise((resolve, reject) => {
    PlayFabClientSDK[method](request, (response, error) => {
      if (error || !response || response.code !== 200)
        reject(error || response || Error("PlayFab request failed"));
      else resolve(response.data);
    });
  });
}
setup(async record => {
  const key = "trial-" + title;
  const id = sessionStorage.getItem(key) || crypto.randomUUID();
  sessionStorage.setItem(key, id);
  const user = await invoke("LoginWithCustomID", {
    TitleId: title, CustomId: id, CreateAccount: true
  });
  const result = await invoke("WritePlayerEvent", {
    EventName: "novelica_block_started", Body: record
  });
  return user.PlayFabId + " / " + result.EventId;
});
</script>
```

4. Game Managerで **PlayStream** のモニターを開いてから送信します。受付成功の横にPlayFabIdとEventIdが出ます。イベント名 `novelica_block_started` を探し、詳細のrun_idと位置を確認します。過去分は **Data Explorer** でタイトルと時間範囲を指定して検索します。検索への反映に時間がかかる場合があります。
5. **成否にかかわらず、手順2の禁止設定を元に戻してください。** 本番ではサーバー側のアカウント作成や検証済みの認証を使います。

**失敗時**　ログイン失敗はTitle ID、プレイヤー作成制限、既存IDの一致を確認します。ログイン成功後に書き込みだけ失敗する場合はタイトルのAPIアクセス設定とイベント名を確認します。PlayFabでは再送も別イベントになるので、同じrun_idの重複に注意します。

公式資料　[JavaScript SDK](https://github.com/PlayFab/JavaScriptSDK)・[匿名ログイン制限](https://learn.microsoft.com/en-us/gaming/playfab/identity/player-identity/platform-specific-authentication/anonymous-login)・[WritePlayerEvent](https://learn.microsoft.com/en-us/rest/api/playfab/client/analytics/write-player-event?view=playfab-rest)・[イベントの確認](https://learn.microsoft.com/en-us/gaming/playfab/get-started/concepts)

## 終了後

- 3社とも、受付表示と管理画面の4項目が一致すれば成功です。端末の時計から作ったrun_idは比較用で、本番の重複排除には使いません。
- ローカルサーバーをCtrl+Cで停止し、ブラウザの試験サイトのデータを消します。不要な匿名アカウントとデータを管理画面で削除し、試験用に変えた設定を戻します。
- 本番ではSDKと接続設定を作品側で管理します。氏名、連絡先、自由記述をこのページに貼らないでください。
