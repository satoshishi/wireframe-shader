Shader "Wireframe/URP/Wireframe"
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
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
        }

        Pass
        {
            Name "Wireframe"
            Tags { "LightMode" = "UniversalForward" }
            
            Cull Back
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            
            #pragma shader_feature_local _FILL_ENABLED
            #pragma shader_feature_local _WORLD_SPACE_THICKNESS
            
            // XRデバイス対応
            #pragma multi_compile _ UNITY_SINGLE_PASS_STEREO STEREO_INSTANCING_ON STEREO_MULTIVIEW_ON
            #pragma multi_compile_instancing
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv2 : TEXCOORD1; // 重心座標
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 barycentric : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor;
                half4 _WireColor;
                half _WireThickness;
                half _WireSmoothness;
            CBUFFER_END

            Varyings vert(Attributes input)
            {
                Varyings output;
                
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

                VertexPositionInputs positionInputs = GetVertexPositionInputs(input.positionOS.xyz);
                output.positionCS = positionInputs.positionCS;
                output.positionWS = positionInputs.positionWS;
                
                // UV2から重心座標を復元（z = 1 - x - y）
                output.barycentric = float3(input.uv2.x, input.uv2.y, 1.0 - input.uv2.x - input.uv2.y);

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);

                float3 bary = input.barycentric;
                
                // スクリーンスペースでの導関数を計算
                float3 dBaryX = ddx(bary);
                float3 dBaryY = ddy(bary);
                
                // 各エッジまでの距離を計算
                float3 deltas = sqrt(dBaryX * dBaryX + dBaryY * dBaryY);
                
                #ifdef _WORLD_SPACE_THICKNESS
                    // ワールド空間での太さ調整
                    float3 posWS = input.positionWS;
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
                    half4 color = lerp(_WireColor, _BaseColor, wireframe);
                #else
                    // ワイヤーのみ（塗りつぶし部分は透明）
                    half4 color = _WireColor;
                    color.a *= (1.0 - wireframe);
                    
                    // 完全に透明なピクセルは破棄
                    clip(color.a - 0.001);
                #endif
                
                return color;
            }
            ENDHLSL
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

            HLSLPROGRAM
            #pragma vertex ShadowVert
            #pragma fragment ShadowFrag
            
            #pragma multi_compile_instancing
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            float3 _LightDirection;

            Varyings ShadowVert(Attributes input)
            {
                Varyings output;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

                float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(input.normalOS);
                
                output.positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, _LightDirection));
                
                #if UNITY_REVERSED_Z
                    output.positionCS.z = min(output.positionCS.z, output.positionCS.w * UNITY_NEAR_CLIP_VALUE);
                #else
                    output.positionCS.z = max(output.positionCS.z, output.positionCS.w * UNITY_NEAR_CLIP_VALUE);
                #endif

                return output;
            }

            half4 ShadowFrag(Varyings input) : SV_Target
            {
                return 0;
            }
            ENDHLSL
        }

        // 深度パス
        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }

            ZWrite On
            ColorMask R
            Cull Back

            HLSLPROGRAM
            #pragma vertex DepthVert
            #pragma fragment DepthFrag
            
            #pragma multi_compile_instancing
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            Varyings DepthVert(Attributes input)
            {
                Varyings output;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                return output;
            }

            half4 DepthFrag(Varyings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                return input.positionCS.z;
            }
            ENDHLSL
        }
    }
    
    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
