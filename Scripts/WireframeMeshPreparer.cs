using UnityEngine;
using System.Collections.Generic;

/// <summary>
/// メッシュに重心座標(Barycentric Coordinates)を設定してワイヤーフレーム描画を可能にするクラス
/// XRデバイス(Magic Leap 2, iOS等)で動作します
/// </summary>
[RequireComponent(typeof(MeshFilter))]
public class WireframeMeshPreparer : MonoBehaviour
{
    [Header("Settings")]
    [Tooltip("Awake時に自動的にメッシュを準備するか")]
    public bool prepareOnAwake = true;
    
    [Tooltip("元のメッシュを保持するか（falseの場合は上書き）")]
    public bool keepOriginalMesh = true;

    private Mesh originalMesh;
    private Mesh wireframeMesh;

    private void Awake()
    {
        if (prepareOnAwake)
        {
            PrepareMesh();
        }
    }

    /// <summary>
    /// メッシュに重心座標を設定する
    /// </summary>
    public void PrepareMesh()
    {
        MeshFilter meshFilter = GetComponent<MeshFilter>();
        if (meshFilter == null || meshFilter.sharedMesh == null)
        {
            Debug.LogError("WireframeMeshPreparer: MeshFilterまたはMeshが見つかりません");
            return;
        }

        originalMesh = meshFilter.sharedMesh;
        wireframeMesh = CreateWireframeMesh(originalMesh);
        meshFilter.sharedMesh = wireframeMesh;
    }

    /// <summary>
    /// 元のメッシュに戻す
    /// </summary>
    public void RestoreOriginalMesh()
    {
        if (originalMesh == null) return;
        
        MeshFilter meshFilter = GetComponent<MeshFilter>();
        if (meshFilter != null)
        {
            meshFilter.sharedMesh = originalMesh;
        }
    }

    /// <summary>
    /// 重心座標付きのメッシュを生成
    /// </summary>
    private Mesh CreateWireframeMesh(Mesh source)
    {
        // 元のメッシュデータを取得
        Vector3[] sourceVertices = source.vertices;
        Vector3[] sourceNormals = source.normals;
        Vector4[] sourceTangents = source.tangents;
        Vector2[] sourceUV = source.uv;
        Color[] sourceColors = source.colors;
        int[] sourceTriangles = source.triangles;

        int triangleCount = sourceTriangles.Length / 3;
        int newVertexCount = triangleCount * 3; // 各三角形で頂点を分離

        // 新しい頂点配列
        Vector3[] newVertices = new Vector3[newVertexCount];
        Vector3[] newNormals = new Vector3[newVertexCount];
        Vector4[] newTangents = sourceTangents.Length > 0 ? new Vector4[newVertexCount] : null;
        Vector2[] newUV = sourceUV.Length > 0 ? new Vector2[newVertexCount] : null;
        Color[] newColors = sourceColors.Length > 0 ? new Color[newVertexCount] : null;
        Vector2[] barycentricCoords = new Vector2[newVertexCount]; // UV2として使用
        int[] newTriangles = new int[sourceTriangles.Length];

        // 重心座標の定義（2Dで十分、3つ目は1-x-yで計算可能）
        Vector2 bary0 = new Vector2(1, 0); // (1, 0, 0)
        Vector2 bary1 = new Vector2(0, 1); // (0, 1, 0)
        Vector2 bary2 = new Vector2(0, 0); // (0, 0, 1)

        // 各三角形を処理
        for (int i = 0; i < triangleCount; i++)
        {
            int srcIdx0 = sourceTriangles[i * 3];
            int srcIdx1 = sourceTriangles[i * 3 + 1];
            int srcIdx2 = sourceTriangles[i * 3 + 2];

            int newIdx0 = i * 3;
            int newIdx1 = i * 3 + 1;
            int newIdx2 = i * 3 + 2;

            // 頂点位置
            newVertices[newIdx0] = sourceVertices[srcIdx0];
            newVertices[newIdx1] = sourceVertices[srcIdx1];
            newVertices[newIdx2] = sourceVertices[srcIdx2];

            // 法線
            if (sourceNormals.Length > 0)
            {
                newNormals[newIdx0] = sourceNormals[srcIdx0];
                newNormals[newIdx1] = sourceNormals[srcIdx1];
                newNormals[newIdx2] = sourceNormals[srcIdx2];
            }

            // タンジェント
            if (newTangents != null)
            {
                newTangents[newIdx0] = sourceTangents[srcIdx0];
                newTangents[newIdx1] = sourceTangents[srcIdx1];
                newTangents[newIdx2] = sourceTangents[srcIdx2];
            }

            // UV
            if (newUV != null)
            {
                newUV[newIdx0] = sourceUV[srcIdx0];
                newUV[newIdx1] = sourceUV[srcIdx1];
                newUV[newIdx2] = sourceUV[srcIdx2];
            }

            // 頂点カラー
            if (newColors != null)
            {
                newColors[newIdx0] = sourceColors[srcIdx0];
                newColors[newIdx1] = sourceColors[srcIdx1];
                newColors[newIdx2] = sourceColors[srcIdx2];
            }

            // 重心座標をUV2に設定
            barycentricCoords[newIdx0] = bary0;
            barycentricCoords[newIdx1] = bary1;
            barycentricCoords[newIdx2] = bary2;

            // 新しいインデックス
            newTriangles[newIdx0] = newIdx0;
            newTriangles[newIdx1] = newIdx1;
            newTriangles[newIdx2] = newIdx2;
        }

        // 新しいメッシュを作成
        Mesh newMesh = new Mesh();
        newMesh.name = source.name + "_Wireframe";
        
        // 頂点数が多い場合は32bitインデックスを使用
        if (newVertexCount > 65535)
        {
            newMesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
        }

        newMesh.vertices = newVertices;
        newMesh.triangles = newTriangles;

        if (sourceNormals.Length > 0)
            newMesh.normals = newNormals;

        if (newTangents != null)
            newMesh.tangents = newTangents;

        if (newUV != null)
            newMesh.uv = newUV;

        if (newColors != null)
            newMesh.colors = newColors;

        // 重心座標をUV2に設定
        newMesh.uv2 = barycentricCoords;

        // バウンディングボックスを再計算
        newMesh.RecalculateBounds();

        return newMesh;
    }

    private void OnDestroy()
    {
        // 生成したメッシュを破棄
        if (wireframeMesh != null && wireframeMesh != originalMesh)
        {
            if (Application.isPlaying)
                Destroy(wireframeMesh);
            else
                DestroyImmediate(wireframeMesh);
        }
    }
}
