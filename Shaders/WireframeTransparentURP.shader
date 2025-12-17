Shader "Wireframe/URP/WireframeTransparent"
{
    Properties
    {
        _WireColor ("Wire Color", Color) = (0, 1, 0, 1)
        _WireThickness ("Wire Thickness", Range(0, 10)) = 1.0
        _WireSmoothness ("Wire Smoothness", Range(0, 10)) = 1.0
        
        [Toggle(_WORLD_SPACE_THICKNESS)] _WorldSpaceThickness ("World Space Thickness", Float) = 0
        [Toggle(_DOUBLE_SIDED)] _DoubleSided ("Double Sided", Float) = 0
    }

    SubShader
    {
        Tags 
        { 
            "RenderType" = "Transparent" 
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Transparent"
            "IgnoreProjector" = "True"
        }

        Pass
        {
            Name "WireframeTransparent"
            Tags { "LightMode" = "UniversalForward" }
            
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            ZTest LEqual
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            
            #pragma shader_feature_local _WORLD_SPACE_THICKNESS
            #pragma shader_feature_local _DOUBLE_SIDED
            
            #pragma multi_compile _ UNITY_SINGLE_PASS_STEREO STEREO_INSTANCING_ON STEREO_MULTIVIEW_ON
            #pragma multi_compile_instancing
            
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv2 : TEXCOORD1;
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
                half4 _WireColor;
                half _WireThickness;
                half _WireSmoothness;
            CBUFFER_END

            // カリングモード
            #ifdef _DOUBLE_SIDED
                #define _CullMode 0 // Off
            #else
                #define _CullMode 2 // Back
            #endif

            Varyings vert(Attributes input)
            {
                Varyings output;
                
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

                VertexPositionInputs positionInputs = GetVertexPositionInputs(input.positionOS.xyz);
                output.positionCS = positionInputs.positionCS;
                output.positionWS = positionInputs.positionWS;
                output.barycentric = float3(input.uv2.x, input.uv2.y, 1.0 - input.uv2.x - input.uv2.y);

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);

                float3 bary = input.barycentric;
                
                float3 dBaryX = ddx(bary);
                float3 dBaryY = ddy(bary);
                float3 deltas = sqrt(dBaryX * dBaryX + dBaryY * dBaryY);
                
                #ifdef _WORLD_SPACE_THICKNESS
                    float3 posWS = input.positionWS;
                    float3 dPosX = ddx(posWS);
                    float3 dPosY = ddy(posWS);
                    float pixelSize = sqrt(dot(dPosX, dPosX) + dot(dPosY, dPosY));
                    float thickness = _WireThickness * 0.01 / max(pixelSize, 0.0001);
                #else
                    float thickness = _WireThickness;
                #endif
                
                float3 smoothing = deltas * _WireSmoothness;
                float3 edge = smoothstep(deltas * thickness, deltas * thickness + smoothing, bary);
                float wireframe = min(edge.x, min(edge.y, edge.z));
                
                half4 color = _WireColor;
                color.a *= (1.0 - wireframe);
                
                // 完全に透明なピクセルは破棄
                clip(color.a - 0.001);
                
                return color;
            }
            ENDHLSL
        }
    }
    
    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
