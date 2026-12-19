#define AO_THRESHOLD 1.0 // [0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0]
#define AO_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0 2.5 3.0 3.5 4.0 4.5 5.0]
#define AO_STRENGTH_PLANT 0.75 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.25 2.5 2.75 3.0 3.25 3.5 3.75 4.0 4.25 4.5 4.75 5.0]
#define AO_RADIUS 10 // [5 10 15 20 25]
#define AO_SAMPLES 9 // [4 9 16 25 36 49 64]
#define AO_MIN_INTENSITY 0.05 // [0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5]

#define GTAO_THRESHOLD 0.1 // [0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0]
#define GTAO_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0 2.5 3.0 3.5 4.0 4.5 5.0]
#define GTAO_STRENGTH_PLANT 0.75 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.25 2.5 2.75 3.0 3.25 3.5 3.75 4.0 4.25 4.5 4.75 5.0]

#define GTAO_NUM_DIRS 2 // [2 4 8 16]
#define GTAO_NUM_STEPS 4 // [1 2 4 8]

#define GTAO_RADIUS 1.5 // [1.0 1.25 1.5 1.75 2.0]
#define GTAO_MIN_RADIUS 0.0
#define GTAO_MAX_RADIUS 100.0

#define GTAO_THICKNESS 0.5

#define GTAO_MIN_INTENSITY 0.05 // [0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.45 0.5]

#define INV_PI sqrt(PI)
#define INV_SQRT_OF_2PI sqrt(2*PI)

const float GTAO_STEP_SCALE = 1.0;

mediump float calcLinearDepth(float depth, float near, float far) {
    mediump float z = depth * 2.0 - 1.0;
    return (2.0 * near * far) / (far + near - z * (far - near));
}

float aoHash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec4 smartDeNoise(sampler2D tex, vec2 uv, float sigma, float kSigma, float threshold)
{
    float radius = round(kSigma*sigma);
    float radQ = radius * radius;
    
    float invSigmaQx2 = .5 / (sigma * sigma);
    float invSigmaQx2PI = INV_PI * invSigmaQx2;
    
    float invThresholdSqx2 = .5 / (threshold * threshold);
    float invThresholdSqrt2PI = INV_SQRT_OF_2PI / threshold;
    
    vec4 centrPx = texture(tex,uv);
    
    float zBuff = 0.0;
    vec4 aBuff = vec4(0.0);
    vec2 size = vec2(textureSize(tex, 0));
    
    for(float x=-radius; x <= radius; x++) {
        float pt = sqrt(radQ-x*x);
        for(float y=-pt; y <= pt; y++) {
            vec2 d = vec2(x,y);

            float blurFactor = exp( -dot(d , d) * invSigmaQx2 ) * invSigmaQx2PI; 
            
            vec4 walkPx =  texture(tex,uv+d/size);

            vec4 dC = walkPx-centrPx;
            float deltaFactor = exp( -dot(dC, dC) * invThresholdSqx2) * invThresholdSqrt2PI * blurFactor;
                                 
            zBuff += deltaFactor;
            aBuff += deltaFactor*walkPx;
        }
    }
    return aBuff/zBuff;
}

float gaussianWeight(float dist, float sigma) {
    return exp(-(dist * dist) / (2.0 * sigma * sigma));
}

#define BLTRL_KERNEL 16 // [0 4 16 36 64 100 144 196 256]
#define BLTRL_KERNEL_RADIUS int(sqrt(BLTRL_KERNEL)/2)

vec4 fastBilateral(sampler2D tex, vec2 uv, float sigma, float threshold) {
    vec4 centerColor = texture2D(tex, uv);
    #if BLTRL_KERNEL == 0
        return centerColor;
    #endif
    float centerDepth = linearizeDepth(texture2D(depthtex0, uv).r, near, far);
    float totalWeight = 0.0;
    vec4 finalColor = vec4(0.0);

    vec2 res = vec2(1080.0 / viewHeight * viewWidth, 1080.0)/(1 + AO_SCALE);
    
    for(int x = -BLTRL_KERNEL_RADIUS; x < BLTRL_KERNEL_RADIUS; x++) {
        for(int y = -BLTRL_KERNEL_RADIUS; y < BLTRL_KERNEL_RADIUS; y++) {
            vec2 offset = vec2(x, y) / res;
            vec2 sampleUV = uv + offset;
            vec4 sampleColor = texture2D(tex, sampleUV);
            float sampleDepth = linearizeDepth(texture2D(depthtex0, sampleUV).r, near, far);

            if(abs(centerDepth - sampleDepth) > 1.5) continue;

            float spatialDistSq = float(x*x + y*y);
            float spatialWeight = gaussianWeight(sqrt(spatialDistSq),sigma);

            float intensityDiff = distance(centerColor.rgb,sampleColor.rgb);
            float rangeWeight = gaussianWeight(intensityDiff, sigma);

            float combinedWeight = spatialWeight * rangeWeight;
            totalWeight += combinedWeight;
            finalColor += sampleColor * combinedWeight;
        }
    }

    return finalColor / totalWeight;
}

float blurDepth(vec2 UVs, sampler2D depthMask) {
    float centerDepth = calcLinearDepth(texture2D(depthMask, UVs).r, near, far);
    float depthAcc = 0.0;
    float weight = 0.0;
    vec2 res = vec2(1080.0 / viewHeight * viewWidth, 1080.0);
    vec2 scaledUVs = UVs * res;
    for(int x = -3; x <= 3; x++) {
        for(int y = -3; y <= 3; y++) {
            vec2 offset = vec2(x, y)/centerDepth;
            vec2 samplePos = scaledUVs + offset;

            vec2 f = fract(samplePos);
            
            vec2 uv_00 = floor(samplePos);
            vec2 uv_10 = vec2(ceil(samplePos.x), floor(samplePos.y));
            vec2 uv_01 = vec2(floor(samplePos.x), ceil(samplePos.y));
            vec2 uv_11 = ceil(samplePos);

            float s_00 = calcLinearDepth(texture2D(depthMask, uv_00/res).r, near, far);
            float s_10 = calcLinearDepth(texture2D(depthMask, uv_10/res).r, near, far);
            float s_01 = calcLinearDepth(texture2D(depthMask, uv_01/res).r, near, far);
            float s_11 = calcLinearDepth(texture2D(depthMask, uv_11/res).r, near, far);

            float s_0 = mix2(s_00, s_10, f.x);
            float s_1 = mix2(s_01, s_11, f.x);

            float depthSample = mix2(s_0, s_1, f.y);

            float sampleWeight = clamp(1 - length(offset)/3.0, 0, 1);
            weight += sampleWeight;

            depthAcc += depthSample * sampleWeight;
        }
    }

    return depthAcc/weight;
}

float calcSSAO(vec2 UVs, vec3 footPos, int kernelSize, sampler2D depthMask, sampler2D normalMap) {
    mediump float centerDepth = calcLinearDepth(texture2D(depthMask, UVs).r, near, far);
    vec3 centerNormal = texture2D(normalMap, UVs).rgb * 2.0 - 1.0;

    vec2 res = vec2(1080.0 / viewHeight * viewWidth, 1080.0);

    int samples = AO_SAMPLES;
    mediump float sampleSize = AO_RADIUS/kernelSize;
    int N = int(floor(sqrt(float(samples))));
    N = max(N, 1);
    int total = N * N;

    mediump float depthDifference = 0.0;

    mediump float depthScale = mix2(0.25, 2.0, clamp(centerDepth / 64.0, 0.0, 1.0));

    for (int i = 0; i < total; i++)
    {
        int ix = i % N;
        int iy = i / N;

        mediump float x = float(ix) - float(N - 1) * 0.5;
        mediump float y = float(iy) - float(N - 1) * 0.5;

        float noise = fract(sin(dot(UVs + float(i), vec2(12.9898,78.233))) * 43758.5453);

        vec2 jitter = vec2(
            cos(noise * 6.28318),
            sin(noise * 6.28318)
        ) * 0.5;

        vec2 offset = (vec2(x,y) + jitter) * AO_RADIUS / res;

        mediump float offsetDepth = calcLinearDepth(texture2D(depthMask, UVs + offset).r, near, far);

        vec3 offsetNormal = texture2D(normalMap, UVs + offset).rgb * 2.0 - 1.0;

        mediump float dd = abs(centerDepth - offsetDepth) / depthScale;
        float normalDiff = length((centerNormal - offsetNormal));

        if(dd > 0.25 || normalDiff == 0.0) continue;

        mediump float weight = 1.0 - smoothstep(AO_THRESHOLD, 1.0, dd);

        mediump float nd = clamp(dot(centerNormal, offsetNormal), 0.0, 1.0);
        mediump float normalFactor = 1.0 - nd;
        normalFactor *= normalFactor;
        normalFactor = mix2(0.25, 1.0, normalFactor);

        depthDifference += weight * normalFactor;
    }

    mediump float ao = 1.0 - pow2(depthDifference / float(total), 0.5) * AO_STRENGTH;
    return clamp(ao, AO_MIN_INTENSITY, 1.0);
}

float calcGTAO(vec2 UVs, vec3 footPos, int kernelSize, sampler2D depthMask, sampler2D normalMap) {
    mediump float centerDepth = blurDepth(UVs, depthMask);
    mediump float skyTest = texture2D(colortex5, UVs).g;
    if(skyTest > 0.0) return 1.0;
    vec3 centerNormal = texture2D(normalMap, UVs).xyz * 2 - 1;
    float radius = GTAO_RADIUS / (centerDepth + 0.001);
    radius = clamp(radius, GTAO_MIN_RADIUS, GTAO_MAX_RADIUS);

    vec2 screenRes = vec2(1080.0 / viewHeight * viewWidth, 1080.0);

    float ao = 0.0;

    float pixelRotation = aoHash(UVs) * 6.28318;
    for(int d = 0; d < GTAO_NUM_DIRS; d++) {
        float angle = (float(d)/float(GTAO_NUM_DIRS)) * 6.28318 + pixelRotation;
        vec2 dir = vec2(cos(angle), sin(angle));

        float horizonAngle = -1e5;

        for(int s = 1; s <= GTAO_NUM_STEPS; s++) {
            float stepDist = (float(s)/float(GTAO_NUM_STEPS)) * radius / screenRes.y;
            vec2 sampleUV = UVs + dir * stepDist;
            mediump float sampleSkyTest = texture2D(colortex5, sampleUV).g;

            float sampleDepth = calcLinearDepth(texture2D(depthMask, sampleUV).r, near, far);
            float deltaDepth = sampleDepth - centerDepth;

            vec3 sampleNormal = texture2D(normalMap, sampleUV).xyz * 2 - 1;
            float deltaNormal = dot(sampleNormal,centerNormal);

            if(abs(deltaDepth) > 5.0) continue;

            if(deltaNormal > 0.25) continue;

            float angleSample = atan(deltaDepth, stepDist);

            horizonAngle = max(horizonAngle, angleSample);
        }

        float occlusionDir = clamp(sin(horizonAngle), 0.0, 1.0);

        ao += smoothstep(GTAO_THRESHOLD, 1.0, occlusionDir);
    }

    ao = 1.0 - pow2(ao / float(GTAO_NUM_DIRS), 1.0) * AO_STRENGTH;
    return clamp(ao, GTAO_MIN_INTENSITY, 1.0);
}

float ign(vec2 pixel) {
    return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

float integrateArc(float h1, float h2, float n) {
    float cosN = cos(n);
    float sinN = sin(n);
    return 0.25 * (
        (-cos(2.0 * h1 - n) + cosN + 2.0 * h1 * sinN) +
        (-cos(2.0 * h2 - n) + cosN + 2.0 * h2 * sinN)
    );
}

float calcGTAO(vec2 uv, vec3 viewPos, vec3 viewNormal) {
    vec3 viewDir = normalize2(-viewPos);

    float projScale = gbufferProjection[1][1] * 0.5;
    float screenRadius = clamp((GTAO_RADIUS * projScale) / max(-viewPos.z, 0.1),0,1);
    if (screenRadius < 0.001) return 1.0;

    vec2 screenAspect = vec2(viewHeight / viewWidth, 1.0);
    vec2 jitterCoord = gl_FragCoord.xy + float(frameCounter % 64) * vec2(0.754877666, 0.56984029);
    float noisePhi = fract(sin(dot(jitterCoord, vec2(12.9898, 78.233))) * 43758.5453) * PI;
    float noiseStep = fract(sin(dot(jitterCoord, vec2(39.346, 11.135))) * 24634.6345);

    float visibility = 0.0;

    for (float slice = 0.0; slice < GTAO_NUM_DIRS; slice++) {
        float phi = (PI / GTAO_NUM_DIRS) * slice + noisePhi;
        vec2 omega = vec2(cos(phi), sin(phi));
        vec2 screenDir = omega * screenAspect;

        vec3 orthoDir = vec3(omega, 0.0) - dot(vec3(omega, 0.0), viewDir) * viewDir;
        vec3 axis = cross(vec3(omega, 0.0), viewDir);
        vec3 projNormal = viewNormal - axis * dot(viewNormal, axis);
        float projNormalLen = length(projNormal);
        if (projNormalLen < 1e-5) continue;

        float cosN = clamp(dot(projNormal / projNormalLen, viewDir), -1.0, 1.0);
        float sgnN = sign(dot(orthoDir, projNormal));
        float n = sgnN * acos(cosN);

        float cosHorizonMin1 = cos(n + HALF_PI);
        float cosHorizonMin2 = cos(n - HALF_PI);
        float maxCosH1 = cosHorizonMin1;
        float maxCosH2 = cosHorizonMin2;

        for (float stepIdx = 0.0; stepIdx < GTAO_NUM_STEPS; stepIdx++) {
            float stepFrac = (stepIdx + noiseStep) / GTAO_NUM_STEPS;
            stepFrac *= stepFrac;
            vec2 sampleOffset = screenDir * (stepFrac * screenRadius);

            // Positive direction (+omega)
            vec2 uv1 = uv + sampleOffset;
            if (uv1 == clamp(uv1, 0.0, 1.0)) {
                vec3 diff1 = getViewPos(uv1, texture2D(depthtex0, uv1).x) - viewPos;
                float dist1 = length(diff1);
                if (dist1 > 1e-4) {
                    float cosH1 = dot(diff1 / dist1, viewDir) - 0.04;
                    float falloff1 = clamp((GTAO_RADIUS - dist1) / GTAO_THICKNESS, 0.0, 1.0);
                    maxCosH1 = max(maxCosH1, mix2(cosHorizonMin1, cosH1, falloff1));
                }
            }

            // Negative direction (-omega)
            vec2 uv2 = uv - sampleOffset;
            if (uv2 == clamp(uv2, 0.0, 1.0)) {
                vec3 diff2 = getViewPos(uv2, texture2D(depthtex0, uv2).x) - viewPos;
                float dist2 = length(diff2);
                if (dist2 > 1e-4) {
                    float cosH2 = dot(diff2 / dist2, viewDir) - 0.04;
                    float falloff2 = clamp((GTAO_RADIUS - dist2) / GTAO_THICKNESS, 0.0, 1.0);
                    maxCosH2 = max(maxCosH2, mix2(cosHorizonMin2, cosH2, falloff2));
                }
            }
        }

        float h1 = n + clamp(acos(clamp(maxCosH1, -1.0, 1.0)) - n, -HALF_PI, HALF_PI);
        float h2 = n + clamp(-acos(clamp(maxCosH2, -1.0, 1.0)) - n, -HALF_PI, HALF_PI);

        visibility += projNormalLen * integrateArc(h1, h2, n);
    }

    return clamp(visibility / GTAO_NUM_DIRS, 0.0, 1.0);
}

float calcAO(vec2 UVs, vec3 footPos, int kernelSize, sampler2D depthMask, sampler2D normalMap) {
    #if AO == 0
        return 1.0;
    #elif AO == 1
        return calcSSAO(UVs, footPos, kernelSize, depthMask, normalMap);
    #elif AO == 2
        return calcGTAO(UVs, footPos, kernelSize, depthMask, normalMap);
    #endif
}

float DHcalcSSAO(vec2 UVs, vec3 footPos, int kernelSize, sampler2D depthMask, sampler2D normalMap) {
    mediump float centerDepth = calcLinearDepth(texture2D(depthMask, UVs).b, near, far);
    vec3 centerNormal = texture2D(normalMap, UVs).rgb * 2.0 - 1.0;

    vec2 res = vec2(1080.0 / viewHeight * viewWidth, 1080.0);

    int samples = AO_SAMPLES;
    mediump float sampleSize = AO_RADIUS/kernelSize;
    int N = int(floor(sqrt(float(samples))));
    N = max(N, 1);
    int total = N * N;

    mediump float depthDifference = 0.0;

    mediump float depthScale = mix2(0.25, 2.0, clamp(centerDepth / 64.0, 0.0, 1.0));

    for (int i = 0; i < total; i++)
    {
        int ix = i % N;
        int iy = i / N;

        mediump float x = float(ix) - float(N - 1) * 0.5;
        mediump float y = float(iy) - float(N - 1) * 0.5;

        float noise = fract(sin(dot(UVs + float(i), vec2(12.9898,78.233))) * 43758.5453);

        vec2 jitter = vec2(
            cos(noise * 6.28318),
            sin(noise * 6.28318)
        ) * 0.5;

        vec2 offset = (vec2(x,y) + jitter) * AO_RADIUS / res;

        mediump float offsetDepth = calcLinearDepth(texture2D(depthMask, UVs + offset).r, near, far);

        vec3 offsetNormal = texture2D(normalMap, UVs + offset).rgb * 2.0 - 1.0;

        mediump float dd = abs(centerDepth - offsetDepth) / depthScale;
        float normalDiff = length((centerNormal - offsetNormal));

        if(dd > 0.25 || normalDiff == 0.0) continue;

        mediump float weight = 1.0 - smoothstep(AO_THRESHOLD, 1.0, dd);

        mediump float nd = clamp(dot(centerNormal, offsetNormal), 0.0, 1.0);
        mediump float normalFactor = 1.0 - nd;
        normalFactor *= normalFactor;
        normalFactor = mix2(0.25, 1.0, normalFactor);

        depthDifference += weight * normalFactor;
    }

    mediump float ao = 1.0 - pow2(depthDifference / float(total), 0.5) * AO_STRENGTH;
    return clamp(ao, AO_MIN_INTENSITY, 1.0);
}

float DHcalcGTAO(vec2 UVs, vec3 footPos, int kernelSize, sampler2D depthMask, sampler2D normalMap) {
    mediump float centerDepth = calcLinearDepth(texture2D(depthMask, UVs).b, dhNearPlane, dhFarPlane);
    mediump float skyTest = texture2D(colortex5, UVs).g;
    if(skyTest > 0.0) return 1.0;
    vec3 centerNormal = texture2D(normalMap, UVs).xyz * 2 - 1;
    float radius = GTAO_RADIUS / (centerDepth + 0.001);
    radius = clamp(radius, GTAO_MIN_RADIUS, GTAO_MAX_RADIUS);

    vec2 screenRes = vec2(1080.0 / viewHeight * viewWidth, 1080.0);

    float ao = 0.0;

    float pixelRotation = aoHash(UVs) * 6.28318;
    for(int d = 0; d < GTAO_NUM_DIRS; d++) {
        float angle = (float(d)/float(GTAO_NUM_DIRS)) * 6.28318 + pixelRotation;
        vec2 dir = vec2(cos(angle), sin(angle));

        float horizonAngle = -1e5;

        for(int s = 1; s <= GTAO_NUM_STEPS; s++) {
            float stepDist = (float(s)/float(GTAO_NUM_STEPS)) * radius / screenRes.y;
            vec2 sampleUV = UVs + dir * stepDist;
            mediump float sampleSkyTest = texture2D(colortex5, sampleUV).g;

            float sampleDepth = calcLinearDepth(texture2D(depthMask, sampleUV).b, dhNearPlane, dhFarPlane);
            float deltaDepth = sampleDepth - centerDepth;

            vec3 sampleNormal = texture2D(normalMap, sampleUV).xyz * 2 - 1;
            float deltaNormal = dot(sampleNormal,centerNormal);

            if(abs(deltaDepth) > 5.0) continue;

            if(deltaNormal > 0.25) continue;

            float angleSample = atan(deltaDepth, stepDist);

            horizonAngle = max(horizonAngle, angleSample);
        }

        float occlusionDir = clamp(sin(horizonAngle), 0.0, 1.0);

        ao += smoothstep(GTAO_THRESHOLD, 1.0, occlusionDir);
    }

    ao = 1.0 - pow2(ao / float(GTAO_NUM_DIRS), 1.0) * AO_STRENGTH * 1.5;
    return clamp(ao, GTAO_MIN_INTENSITY, 1.0);
}

float DHcalcAO(vec2 UVs, vec3 footPos, int kernelSize, sampler2D depthMask, sampler2D normalMap) {
    #if AO == 0
        return 1.0;
    #elif AO == 1
        return DHcalcSSAO(UVs, footPos, kernelSize, depthMask, normalMap);
    #elif AO == 2
        return DHcalcGTAO(UVs, footPos, kernelSize, depthMask, normalMap);
    #endif
}
