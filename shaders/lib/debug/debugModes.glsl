vec4 debugColor() {
        if(texture2D(colortex5, TexCoords).r > 0 && texture2D(depthtex1, TexCoords).r - texture2D(depthtex0, TexCoords).r > 0f) {

        linearDepth0 = linearizeDepth(texture2D(depthtex0, TexCoords).r, near, far);
        linearDepth1 = linearizeDepth(texture2D(depthtex1, TexCoords).r, near, far);
        mediump vec2 refractionUVs = TexCoords;
        mediump vec3 viewPos = screenToView(TexCoords,texture2D(depthtex0, TexCoords).r);
        mediump vec3 viewPos2 = screenToView(TexCoords,texture2D(depthtex1, TexCoords).r);

        mediump vec3 footPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;

        float distanceFromCamera = length(footPos);

        Normal = normalize2(texture2D(colortex1, TexCoords).rgb * 2.0f -1.0f);

        mediump float isRain = texture2D(colortex3, TexCoords).r;

        //outcolor = vec4(pow2(waterFunction(TexCoords, worldPos, worldPos2, Normal, 1.0, isRain, refractionUVs),vec3(1/GAMMA)),1.0);
        return vec4(pow2(calcWater(TexCoords, viewPos, viewPos2, Normal, isRain, refractionUVs, distanceFromCamera), vec3(1/GAMMA)), 1.0);
    } else {
        return texture2D(colortex0, TexCoords);   
    }
}

vec4 debugOutput(int mode) {
    vec4 outputValue = vec4(0.0);
    switch(mode) {
        case 0:
            outputValue = debugColor();
            break;
        case 1:
            outputValue = abs(texture2D(colortex1, TexCoords) * 2 - 1);
            break;
        case 2:
            outputValue = texture2D(colortex2,TexCoords);
            break;
        case 3:
            outputValue = texture2D(colortex3, TexCoords);
            break;
        case 4:
            outputValue = texture2D(colortex4, TexCoords);
            break;
        case 5:
            outputValue = texture2D(colortex5, TexCoords);
            break;
        case 6:
            linearDepth0 = linearizeDepth(texture2D(depthtex0, TexCoords).r, near, far);
            outputValue = vec4(getDepthMask(colortex13, cSampler11));
            break;
        case 7:
            outputValue = vec4(getDistMask(colortex6)/dhFarPlane);
            break;
        case 8:
            outputValue = vec4(linearizeDepth(getDepth1(TexCoords),near,far) - linearizeDepth(texture2D(depthtex0, TexCoords).x,near,far));
            break;
        case 9:
            outputValue = vec4(antialiasing(TexCoords, colortex0), 1.0);
            break;
        case 13:
            outputValue = vec4(mix2(fastBilateral(cSampler15,TexCoords,250.0,1.0).z, texture2D(colortex6,TexCoords).z, linearizeDepth(texture2D(depthtex0, TexCoords).r,near,far)/far));
            break;
        default:
            outputValue = debugColor();
            break;
    }
    return outputValue;
}