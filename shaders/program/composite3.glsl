#ifdef FRAGMENT_SHADER
    #define PI 3.14159265358979323846f
    #define HALF_PI 1.5707963267948966f
    
    #include "/lib/includes2.glsl"
    #include "/lib/optimizationFunctions.glsl"
    #include "/lib/data/settings.glsl"
    #include "/lib/colorFunctions.glsl"

    uniform float near;
    uniform float far;

    #ifdef DISTANT_HORIZONS
        uniform float dhFarPlane;
        uniform float dhNearPlane;
    #else
        float dhFarPlane = far;
        float dhNearPlane = near;
    #endif

    in vec2 TexCoords;

    uniform float viewWidth;
    uniform float viewHeight;

    uniform int frameCounter;

    #include "/lib/misc/buffers.glsl"
    #include "/lib/post/gaussianBlur.glsl"

    uniform sampler2D depthtex0;
    uniform sampler2D depthtex1;
    uniform sampler2D colortex1;
    uniform sampler2D colortex6;
    uniform sampler2D colortex5;
    
    vec3 getViewPos(vec2 uv, float depth) {
        vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
        vec4 viewPos = gbufferProjectionInverse * vec4(ndc, 1.0);
        return viewPos.xyz/viewPos.w;
    }

    #include "/lib/lighting/ambientOcclusion.glsl"

    layout (rgba8) uniform image2D cimage15;

    /* RENDERTARGETS:21 */
    layout(location = 0) out vec4 outAO;

    void main() {
        vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
        
        float depth = texture2D(depthtex1, uv).x;

        mediump float waterTest = texture2D(colortex5, uv).r;

        if(depth != texture2D(depthtex0, uv).x) {
            outAO = vec4(1.0);
            return;
        }

        vec3 Normal = texture2D(colortex1, uv).xyz * 2 - 1;
        vec3 viewNormal = normalize2((gbufferModelView * vec4(Normal, 1.0)).xyz);

        float aoAmount = 1.0;
        float depthTest = step(1.0, depth);
        vec3 viewPos = getViewPos(uv, depth);
        vec3 footPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
        #if AO == 1
            if(depthTest < 1.0) aoAmount = calcSSAO(uv, footPos, 25, depthtex1, colortex1);
            else aoAmount = DHcalcSSAO(uv, footPos, 25, colortex6, colortex1);
        #elif AO == 2
            //if(depthTest < 1.0) aoAmount = calcGTAO(uv, footPos, 25, depthtex0, colortex1);
            //else aoAmount = DHcalcGTAO(uv, footPos, 25, colortex6, colortex1);
            aoAmount = calcGTAO(uv, viewPos, viewNormal);
        #endif

        //imageStore(cimage15, ivec2(TexCoords * imageSize(cimage15)), vec4(aoAmount));
        outAO = vec4(aoAmount);
    }
#endif

#ifdef VERTEX_SHADER
    out vec2 TexCoords;

    void main() {
        gl_Position = ftransform();
        TexCoords = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    }
#endif