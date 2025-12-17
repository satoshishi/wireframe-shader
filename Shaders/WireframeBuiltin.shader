Shader "Wireframe/Builtin/Wireframe"
{
    Properties
    {
        _BaseColor ("Base Color", Color) = (0.1, 0.1, 0.1, 1)
        _WireColor ("Wire Color", Color) = (0, 1, 0, 1)
        _WireThickness ("Wire Thickness", Range(0, 10)) = 1.0
        _WireSmoothness ("Wire Smoothness", Range(0, 10)) = 1.0
        
        [Toggle(_FILL_ENABLED)] _FillEnabled ("Fill Enabled", Float) = 1
        [Toggle(_WORLD_SPACE_THICKNESS)] _WorldSpaceThickness ("World Space Thickness", Float) = 0
    }

    SubShader
    {
        Tags 
        { 
            "RenderType" = "Opaque" 
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "Wireframe"
            Tags { "LightMode" = "ForwardBase" }
            
            Cull Back
            ZWrite On
            ZTest LEqual

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            
            #pragma shader_feature_local _FILL_ENABLED
            #pragma shader_feature_local _WORLD_SPACE_THICKNESS
            
            // XRデバイス対応
            #pragma multi_compile _ UNITY_SINGLE_PASS_STEREO STEREO_INSTANCING_ON STEREO_MULTIVIEW_ON
            #pragma multi_compile_instancing
            
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv2 : TEXCOORD1; // 重心座標
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float3 barycentric : TEXCOORD0;
                float3 worldPos : TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            fixed4 _BaseColor;
            fixed4 _WireColor;
            half _WireThickness;
            half _WireSmoothness;

            v2f vert(appdata v)
            {
                v2f o;
                
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);

                o.pos = UnityObjectToClipPos(v.vertex);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                
                // UV2から重心座標を復元（z = 1 - x - y）
                o.barycentric = float3(v.uv2.x, v.uv2.y, 1.0 - v.uv2.x - v.uv2.y);

                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);

                float3 bary = i.barycentric;
                
                // スクリーンスペースでの導関数を計算
                float3 dBaryX = ddx(bary);
                float3 dBaryY = ddy(bary);
                
                // 各エッジまでの距離を計算
                float3 deltas = sqrt(dBaryX * dBaryX + dBaryY * dBaryY);
                
                #ifdef _WORLD_SPACE_THICKNESS
                    // ワールド空間での太さ調整
                    float3 posWS = i.worldPos;
                    float3 dPosX = ddx(posWS);
                    float3 dPosY = ddy(posWS);
                    float pixelSize = sqrt(dot(dPosX, dPosX) + dot(dPosY, dPosY));
                    float thickness = _WireThickness * 0.01 / max(pixelSize, 0.0001);
                #else
                    float thickness = _WireThickness;
                #endif
                
                // エッジからの距離を正規化
                float3 smoothing = deltas * _WireSmoothness;
                float3 edge = smoothstep(deltas * thickness, deltas * thickness + smoothing, bary);
                
                // 最も近いエッジの値を使用
                float wireframe = min(edge.x, min(edge.y, edge.z));
                
                #ifdef _FILL_ENABLED
                    // 塗りつぶしとワイヤーをブレンド
                    fixed4 color = lerp(_WireColor, _BaseColor, wireframe);
                #else
                    // ワイヤーのみ
                    fixed4 color = _WireColor;
                    color.a *= (1.0 - wireframe);
                    clip(color.a - 0.001);
                #endif
                
                return color;
            }
            ENDCG
        }
        
        // 影のパス
        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }

            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Back

            CGPROGRAM
            #pragma vertex shadowVert
            #pragma fragment shadowFrag
            #pragma multi_compile_shadowcaster
            #pragma multi_compile_instancing
            
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                V2F_SHADOW_CASTER;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            v2f shadowVert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                TRANSFER_SHADOW_CASTER_NORMALOFFSET(o)
                return o;
            }

            fixed4 shadowFrag(v2f i) : SV_Target
            {
                SHADOW_CASTER_FRAGMENT(i)
            }
            ENDCG
        }
    }
    
    FallBack "Diffuse"
}
