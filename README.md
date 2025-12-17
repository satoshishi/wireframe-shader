# Unity ワイヤーフレームシェーダー（XRデバイス対応）

重心座標（Barycentric Coordinates）を使用したワイヤーフレーム描画システムです。
Magic Leap 2、iOS（Metal）、Android などのXRデバイスで動作します。

## 特徴

- **クロスプラットフォーム**: ジオメトリシェーダーを使用しないため、全プラットフォームで動作
- **URP / Built-in RP 対応**: 両方のレンダリングパイプラインに対応
- **XR対応**: シングルパスステレオレンダリング、GPUインスタンシングに対応
- **カスタマイズ可能**: ワイヤーの色、太さ、スムーズネスを調整可能

## ファイル構成

```
Wireframe/
├── Scripts/
│   ├── WireframeMeshPreparer.cs    # メッシュに重心座標を設定
│   └── WireframeRenderer.cs        # 簡単に使えるヘルパーコンポーネント
├── Shaders/
│   ├── WireframeURP.shader         # URP用シェーダー
│   ├── WireframeBuiltin.shader     # Built-in RP用シェーダー
│   └── WireframeTransparentURP.shader # 透過ワイヤー用（URP）
└── README.md
```

## インストール

1. `Wireframe` フォルダを `Assets` フォルダにコピー
2. URPを使用している場合は、シェーダーが正しくコンパイルされることを確認

## 使い方

### 方法1: WireframeRenderer コンポーネントを使用（推奨）

1. ワイヤーフレーム表示したいオブジェクトを選択
2. `Add Component` → `Wireframe Renderer` を追加
3. インスペクターで設定を調整：
   - **Pipeline**: 使用しているレンダリングパイプラインを選択
   - **Mode**: 表示モードを選択
   - **Wire Color**: ワイヤーの色
   - **Base Color**: 塗りつぶしの色
   - **Wire Thickness**: ワイヤーの太さ
   - **Wire Smoothness**: アンチエイリアスの強さ

### 方法2: 手動で設定

1. オブジェクトに `WireframeMeshPreparer` コンポーネントを追加
2. ワイヤーフレームシェーダーを使用したマテリアルを作成
3. オブジェクトにマテリアルを適用

```csharp
// コードから設定する例
var preparer = gameObject.AddComponent<WireframeMeshPreparer>();
preparer.PrepareMesh();

var material = new Material(Shader.Find("Wireframe/URP/Wireframe"));
material.SetColor("_WireColor", Color.green);
material.SetFloat("_WireThickness", 1.5f);
GetComponent<MeshRenderer>().material = material;
```

## 表示モード

| モード | 説明 |
|--------|------|
| SolidWithWire | 塗りつぶし + ワイヤー |
| WireframeOnly | ワイヤーのみ（透過） |
| WireframeOpaque | ワイヤーのみ（不透明背景） |

## シェーダープロパティ

| プロパティ | 説明 |
|-----------|------|
| _BaseColor | 塗りつぶしの色 |
| _WireColor | ワイヤーの色 |
| _WireThickness | ワイヤーの太さ (0-10) |
| _WireSmoothness | エッジのスムーズさ (0-10) |
| _FillEnabled | 塗りつぶしの有効/無効 |
| _WorldSpaceThickness | ワールド空間で一定の太さにするか |

## 注意事項

### 頂点数の増加
重心座標方式では、三角形ごとに頂点を分離するため、メッシュの頂点数が約3倍になります。
大量のポリゴンを持つメッシュでは、メモリ使用量とパフォーマンスに注意してください。

### 対角線の表示
四角形を2つの三角形で表現しているメッシュでは、対角線も表示されます。
これは重心座標方式の制限です。

### 動的メッシュ
頻繁に変形するメッシュでは、毎回 `PrepareMesh()` を呼び出す必要があり、
パフォーマンスに影響する可能性があります。

## トラブルシューティング

### ワイヤーが表示されない
- シェーダーが正しくインポートされているか確認
- メッシュにUV2チャンネルが設定されているか確認（`WireframeMeshPreparer`を使用していれば自動設定）

### ピンク色で表示される
- 使用しているパイプラインに対応したシェーダーを選択しているか確認
- URPの場合は `Wireframe/URP/Wireframe` を使用

### XRで正しく表示されない
- シングルパスインスタンスレンダリングを使用している場合、シェーダーのマルチコンパイルが正しく設定されているか確認

## ライセンス

MIT License
