using UnityEngine;

/// <summary>
/// ワイヤーフレーム表示を簡単に切り替えられるコンポーネント
/// </summary>
[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
[ExecuteInEditMode]
public class WireframeRenderer : MonoBehaviour
{
    public enum RenderPipeline
    {
        BuiltIn,
        URP
    }

    public enum WireframeMode
    {
        SolidWithWire,      // 塗りつぶし + ワイヤー
        WireframeOnly,      // ワイヤーのみ（透過）
        WireframeOpaque     // ワイヤーのみ（不透明背景）
    }

    [Header("Pipeline Settings")]
    [Tooltip("使用するレンダリングパイプライン")]
    public RenderPipeline pipeline = RenderPipeline.URP;

    [Header("Wireframe Settings")]
    public WireframeMode mode = WireframeMode.SolidWithWire;
    
    [ColorUsage(false, false)]
    public Color wireColor = Color.green;
    
    [ColorUsage(false, false)]
    public Color baseColor = new Color(0.1f, 0.1f, 0.1f, 1f);
    
    [Range(0f, 10f)]
    public float wireThickness = 1f;
    
    [Range(0f, 10f)]
    public float wireSmoothness = 1f;
    
    [Tooltip("ワールド空間で一定の太さにするか")]
    public bool worldSpaceThickness = false;

    [Header("Debug")]
    [Tooltip("エディタでプレビューするか")]
    public bool previewInEditor = true;

    private Material wireframeMaterial;
    private Material originalMaterial;
    private MeshRenderer meshRenderer;
    private WireframeMeshPreparer meshPreparer;
    private bool isInitialized = false;

    // シェーダー名
    private const string SHADER_URP = "Wireframe/URP/Wireframe";
    private const string SHADER_URP_TRANSPARENT = "Wireframe/URP/WireframeTransparent";
    private const string SHADER_BUILTIN = "Wireframe/Builtin/Wireframe";

    private void OnEnable()
    {
        Initialize();
        ApplyWireframe();
    }

    private void OnDisable()
    {
        RestoreOriginal();
    }

    private void OnValidate()
    {
        if (isInitialized && (Application.isPlaying || previewInEditor))
        {
            UpdateMaterialProperties();
        }
    }

    private void Initialize()
    {
        if (isInitialized) return;

        meshRenderer = GetComponent<MeshRenderer>();
        if (meshRenderer != null && meshRenderer.sharedMaterial != null)
        {
            originalMaterial = meshRenderer.sharedMaterial;
        }

        // メッシュ準備コンポーネントを追加または取得
        meshPreparer = GetComponent<WireframeMeshPreparer>();
        if (meshPreparer == null)
        {
            meshPreparer = gameObject.AddComponent<WireframeMeshPreparer>();
            meshPreparer.prepareOnAwake = false;
        }

        isInitialized = true;
    }

    private void ApplyWireframe()
    {
        if (!isInitialized) Initialize();

        // メッシュを準備
        if (meshPreparer != null)
        {
            meshPreparer.PrepareMesh();
        }

        // マテリアルを作成
        CreateMaterial();
        UpdateMaterialProperties();

        // マテリアルを適用
        if (meshRenderer != null && wireframeMaterial != null)
        {
            meshRenderer.sharedMaterial = wireframeMaterial;
        }
    }

    private void RestoreOriginal()
    {
        if (meshRenderer != null && originalMaterial != null)
        {
            meshRenderer.sharedMaterial = originalMaterial;
        }

        if (meshPreparer != null)
        {
            meshPreparer.RestoreOriginalMesh();
        }

        // マテリアルを破棄
        if (wireframeMaterial != null)
        {
            if (Application.isPlaying)
                Destroy(wireframeMaterial);
            else
                DestroyImmediate(wireframeMaterial);
            wireframeMaterial = null;
        }
    }

    private void CreateMaterial()
    {
        string shaderName = GetShaderName();
        Shader shader = Shader.Find(shaderName);

        if (shader == null)
        {
            Debug.LogError($"WireframeRenderer: シェーダー '{shaderName}' が見つかりません。Assets/Wireframe/Shaders にシェーダーファイルを配置してください。");
            return;
        }

        if (wireframeMaterial != null)
        {
            if (Application.isPlaying)
                Destroy(wireframeMaterial);
            else
                DestroyImmediate(wireframeMaterial);
        }

        wireframeMaterial = new Material(shader);
        wireframeMaterial.name = "WireframeMaterial_" + gameObject.name;
    }

    private string GetShaderName()
    {
        switch (pipeline)
        {
            case RenderPipeline.URP:
                return mode == WireframeMode.WireframeOnly ? SHADER_URP_TRANSPARENT : SHADER_URP;
            case RenderPipeline.BuiltIn:
            default:
                return SHADER_BUILTIN;
        }
    }

    private void UpdateMaterialProperties()
    {
        if (wireframeMaterial == null) return;

        wireframeMaterial.SetColor("_WireColor", wireColor);
        wireframeMaterial.SetColor("_BaseColor", baseColor);
        wireframeMaterial.SetFloat("_WireThickness", wireThickness);
        wireframeMaterial.SetFloat("_WireSmoothness", wireSmoothness);

        // Fill有効/無効
        bool fillEnabled = mode != WireframeMode.WireframeOnly && mode != WireframeMode.WireframeOpaque;
        if (wireframeMaterial.HasProperty("_FillEnabled"))
        {
            wireframeMaterial.SetFloat("_FillEnabled", fillEnabled ? 1f : 0f);
            
            if (fillEnabled)
                wireframeMaterial.EnableKeyword("_FILL_ENABLED");
            else
                wireframeMaterial.DisableKeyword("_FILL_ENABLED");
        }

        // ワールドスペース太さ
        if (wireframeMaterial.HasProperty("_WorldSpaceThickness"))
        {
            wireframeMaterial.SetFloat("_WorldSpaceThickness", worldSpaceThickness ? 1f : 0f);
            
            if (worldSpaceThickness)
                wireframeMaterial.EnableKeyword("_WORLD_SPACE_THICKNESS");
            else
                wireframeMaterial.DisableKeyword("_WORLD_SPACE_THICKNESS");
        }
    }

    /// <summary>
    /// ワイヤーフレーム表示を更新（ランタイムで設定を変更した後に呼ぶ）
    /// </summary>
    public void Refresh()
    {
        RestoreOriginal();
        isInitialized = false;
        Initialize();
        ApplyWireframe();
    }

    /// <summary>
    /// ワイヤーの色をランタイムで変更
    /// </summary>
    public void SetWireColor(Color color)
    {
        wireColor = color;
        if (wireframeMaterial != null)
        {
            wireframeMaterial.SetColor("_WireColor", color);
        }
    }

    /// <summary>
    /// ワイヤーの太さをランタイムで変更
    /// </summary>
    public void SetWireThickness(float thickness)
    {
        wireThickness = thickness;
        if (wireframeMaterial != null)
        {
            wireframeMaterial.SetFloat("_WireThickness", thickness);
        }
    }
}
