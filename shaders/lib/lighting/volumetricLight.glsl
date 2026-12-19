float calcDepth(float depth, float near, float far) {
    return (near * far) / (depth * (near - far) + far);
}

float linearDepth(float depth, float near, float far) {
    float z = depth * 2.0 - 1.0;
    return (2.0 * near * far) / (far + near - z * (far - near));
}

float getBrightness(vec2 UVs) {
    vec3 color = texture2D(colortex14, UVs).rgb;
    return dot(color, vec3(0.299, 0.587, 0.114));
}

#define BRIGHTNESS_THRESHOLD_MIN 0.45 // [0.0 0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0]
#define BRIGHTNESS_THRESHOLD_MAX 0.55 // [0.0 0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0]

#define GODRAY_SAMPLES 4 // [2 4 8 16 24 32 64 128]
#define GODRAY_DENSITY 0.8 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0]
#define GODRAY_DECAY 0.95 // [0.0 0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0]
#define GODRAY_EXPOSURE 0.3 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0]

float getBrightnessMask(vec3 sunPos, vec2 UVs, sampler2D depthTex) {
    vec3 normalMap = texture2D(colortex1, UVs).xyz * 2 - 1;
    vec2 ndc = UVs * 2 - 1;
    vec3 clipSpace = normalMap;
    //vec4 viewSpace = gbufferModelView * vec4(clipSpace, 1.0);
    //viewSpace /= viewSpace.w;

    vec4 worldSpace = normalize2(vec4(clipSpace.xyz, 1.0));
    worldSpace /= worldSpace.w;

    vec4 sunWorldPos = normalize2(gbufferModelViewInverse * vec4(sunPos, 1.0));
    sunWorldPos /= sunWorldPos.w;

    float mask = (1 - dot(worldSpace, sunWorldPos)) * step(-sunWorldPos.x, worldSpace.x);

    return mask;
}

vec3 GetShadowSpace(vec3 screenPos) {
    vec4 clipPos = vec4(screenPos * 2.0 - 1.0, 1.0);
    vec4 viewPos = gbufferProjectionInverse * clipPos;
    viewPos /= viewPos.w;

    vec4 worldPos = gbufferModelViewInverse * viewPos;

    vec4 shadowPos = shadowModelView * worldPos;
    shadowPos = shadowProjection * shadowPos;
    shadowPos /= shadowPos.w;

    return shadowPos.xyz * 0.5 + 0.5;
}

vec3 calcGodrays(vec2 uv) {
    float depth = texture2D(depthtex1, uv).r;

    if(depth == 1.0) {
        depth = 0.99;
    }

    vec3 startPos = vec3(uv, 0.0);
    vec3 endPos = vec3(uv, depth);

    vec3 rayColor = vec3(0.0);

    for(int i = 0; i < GODRAY_SAMPLES; i++) {
        float t = float(i) / float(GODRAY_SAMPLES);
        vec3 currentScreenPos = mix2(startPos, endPos, t);

        vec3 shadowCoord = GetShadowSpace(currentScreenPos);

        float shadowDepth = texture2D(shadowtex0, shadowCoord.xy).r;

        if(shadowDepth > shadowCoord.z - 0.001) {
            rayColor += vec3(1.0, 0.9, 0.7);
        }
    }

    return (rayColor / float(GODRAY_SAMPLES)) * GODRAY_EXPOSURE;
}