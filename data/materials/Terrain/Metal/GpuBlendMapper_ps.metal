// Our terrain has the following pattern:
//
//	 1N  10   11
//		o-o-o
//		|/|/|
//	 0N	o-+-o 01
//		|/|/|
//		o-o-o
//	 NN  N0   N1
//
// We need to calculate the normal of the vertex in
// the center '+', which is shared by 6 triangles.

#include <metal_stdlib>
using namespace metal;

struct PS_INPUT
{
	float2 uv0;
};

struct Params
{
    float2 heightMapResolution;
    float3 vScale;
    float terrainWorldSize;
    float4 Hmin;
    float4 Hmax;
    float4 Hsmt;
    float4 Amin;
    float4 Amax;
    float4 Asmt;
    float4 Nonly;
    float3 Nnext;
    float3 Nprev;
    float2 Nnext2;
    float3 Nfreq;
    float3 Noct;
    float3 Npers;
    float3 Npow;
    float2 Nfreq2;
    float2 Noct2;
    float2 Npers2;
    float2 Npow2;
};

float3 mod289(float3 x) {	return x - floor(x * (1.0 / 289.0)) * 289.0;  }
float2 mod289(float2 x) {	return x - floor(x * (1.0 / 289.0)) * 289.0;  }

float3 permute(float3 x) {	return mod289( ((x*34.0) + 1.0) * x);  }

float snoise1(float2 v)
{
	const float4 C = float4(
		0.211324865405187,  // (3.0-sqrt(3.0))/6.0
		0.366025403784439,  // 0.5*(sqrt(3.0)-1.0)
		-0.577350269189626, // -1.0 + 2.0 * C.x
		0.024390243902439); // 1.0 / 41.0

	//  First corner
	float2 i = floor(v + dot(v, C.yy));
	float2 x0 = v - i + dot(i, C.xx);

	//  Other corners
	float2 i1;
	i1 = (x0.x > x0.y) ? float2(1.0, 0.0) : float2(0.0, 1.0);
	// x0 = x0 - 0.0 + 0.0 * C.xx;
	// x1 = x0 - i1  + 1.0 * C.xx;
	// x2 = x0 - 1.0 + 2.0 * C.xx;
	float4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;

	//  Permutations
	i = mod289(i);  // Avoid truncation effects
	float3 p = permute( permute(
		i.y + float3(0.0, i1.y, 1.0)) +
		i.x + float3(0.0, i1.x, 1.0));

	float3 m = max(0.5 - float3(dot(x0,x0), dot(x12.xy,x12.xy), dot(x12.zw,x12.zw)), 0.0);
	m = m*m;  m = m*m;

	//  Gradients: 41 points uniformly over a line, mapped onto a diamond.
	//  The ring size 17*17 = 289 is close to a multiple of 41 (41*7 = 287)
	float3 x = 2.0 * fract(p * C.www) - 1.0;
	float3 h = abs(x) - 0.5;
	float3 ox = floor(x + 0.5);
	float3 a0 = x - ox;

	//  Normalise gradients implicitly by scaling m
	//  Approximation of: m *= inversesqrt( a0*a0 + h*h );
	m *= 1.79284291400159 - 0.85373472095314 * ( a0*a0 + h*h );

	//  Compute final noise value at P
	float3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	//return 130.0 * dot(m, g);  // -1..1
	return 0.5 + 0.5 * 130.0 * dot(m, g);  // 0..1
}

float snoise(float2 v, float zoom, int octaves, float persistence)
{
    float total = 0.0;
    for (int i=0; i < 5; i++)  // const loop
    {
        float frequency = pow(2.f, float(i));
        float amplitude = pow(persistence, float(i));
        float nval = snoise1(v * frequency * zoom) * amplitude;
        total += i < octaves ? nval : 0.f;
    }
    //return total;
    float m = (persistence - 0.1f) * -0.83f + 1.f;
    return total * m;
    // pers = 0.7, mul = 0.5  pers = 0.1, mul = 1
}

//     xa  xb
//1    .___.
//0__./     \.___
//   xa-s    xb+s   // val, min, max, smooth range
float linRange(float x, float xa, float xb, float s)
{
	float lr = x < xa ? (x-xa)/s+1.f : (xb-x)/s+1.f;
	return clamp( lr, 0.0,1.0);
}


//--------------------------------------------------------------------------------------------------

fragment float4 main_metal
(
	PS_INPUT inPs [[stage_in]],

	texture2d<float, access::read> heightMap [[texture(0)]],

	constant Params &p [[buffer(PARAMETER_SLOT)]]
)
{
	int2 iCoord = int2( inPs.uv0 * p.heightMapResolution );

	int3 xN01;
	xN01.x = max( iCoord.x - 1, 0 );
	xN01.y = iCoord.x;
	xN01.z = min( iCoord.x + 1, int(p.heightMapResolution.x) - 1 );
	int3 yN01;
	yN01.x = max( iCoord.y - 1, 0 );
	yN01.y = iCoord.y;
	yN01.z = min( iCoord.y + 1, int(p.heightMapResolution.y) - 1 );

	float heightNN = heightMap.read( ushort2( xN01.x, yN01.x ) ).x * p.vScale.y;
	float heightN0 = heightMap.read( ushort2( xN01.y, yN01.x ) ).x * p.vScale.y;

	float height0N = heightMap.read( ushort2( xN01.x, yN01.y ) ).x * p.vScale.y;
	float height00 = heightMap.read( ushort2( xN01.y, yN01.y ) ).x * p.vScale.y;
	float height01 = heightMap.read( ushort2( xN01.z, yN01.y ) ).x * p.vScale.y;

	float height10 = heightMap.read( ushort2( xN01.y, yN01.z ) ).x * p.vScale.y;
	float height11 = heightMap.read( ushort2( xN01.z, yN01.z ) ).x * p.vScale.y;

	float3 vNN = float3( -p.vScale.x, heightNN, -p.vScale.z );
	float3 vN0 = float3( -p.vScale.x, heightN0,  0 );

	float3 v0N = float3(  0, height0N, -p.vScale.z );
	float3 v00 = float3(  0, height00,  0 );
	float3 v01 = float3(  0, height01,  p.vScale.z );

	float3 v10 = float3(  p.vScale.x, height10,  0 );
	float3 v11 = float3(  p.vScale.x, height11,  p.vScale.z );

	float3 vNormal = float3( 0, 0, 0 );

	vNormal += cross( (v01 - v00), (v11 - v00) );
	vNormal += cross( (v11 - v00), (v10 - v00) );
	vNormal += cross( (v10 - v00), (v0N - v00) );
	vNormal += cross( (v0N - v00), (vNN - v00) );
	vNormal += cross( (vNN - v00), (vN0 - v00) );
	vNormal += cross( (vN0 - v00), (v01 - v00) );

	vNormal = normalize( vNormal );

	//  for blendmap
	float a = max(0.0, acos(clamp(vNormal.y, -1.0f, 1.0f)) * 180.0 / 3.1415926536);  // get angle in degrees



	float h = heightMap.read(uint2(iCoord)).x;
	float2 uv1 = float2(inPs.uv0.x, 1.0 - inPs.uv0.y);
	float2 tuv = uv1 * p.terrainWorldSize / 512.f;


	//  blendmap  ----

	//  ter ang,h ranges  (turned off if noise only)
	float l0a = p.Nonly.x < 0.1f ? 0.f : linRange(a, p.Amin.x, p.Amax.x, p.Asmt.x) * linRange(h, p.Hmin.x, p.Hmax.x, p.Hsmt.x), l0 = l0a;
	float l1a = p.Nonly.y < 0.1f ? 0.f : linRange(a, p.Amin.y, p.Amax.y, p.Asmt.y) * linRange(h, p.Hmin.y, p.Hmax.y, p.Hsmt.y), l1 = l1a;
	float l2a = p.Nonly.z < 0.1f ? 0.f : linRange(a, p.Amin.z, p.Amax.z, p.Asmt.z) * linRange(h, p.Hmin.z, p.Hmax.z, p.Hsmt.z), l2 = l2a;
	float l3a = p.Nonly.w < 0.1f ? 0.f : linRange(a, p.Amin.w, p.Amax.w, p.Asmt.w) * linRange(h, p.Hmin.w, p.Hmax.w, p.Hsmt.w), l3 = l3a;

	//  noise par
	float n0 = p.Nnext.x < 0.01f ? 0.f : p.Nnext.x * pow( snoise(tuv, p.Nfreq.x, int(p.Noct.x), p.Npers.x), p.Npow.x);
	float n1 = p.Nnext.y < 0.01f ? 0.f : p.Nnext.y * pow( snoise(tuv, p.Nfreq.y, int(p.Noct.y), p.Npers.y), p.Npow.y);
	float n2 = p.Nnext.z < 0.01f ? 0.f : p.Nnext.z * pow( snoise(tuv, p.Nfreq.z, int(p.Noct.z), p.Npers.z), p.Npow.z);

	float p1 = p.Nprev.x < 0.01f ? 0.f : p.Nprev.x * pow( snoise(tuv, p.Nfreq.x+3.f, int(p.Noct.x), p.Npers.x), p.Npow.x);
	float p2 = p.Nprev.y < 0.01f ? 0.f : p.Nprev.y * pow( snoise(tuv, p.Nfreq.y+3.f, int(p.Noct.y), p.Npers.y), p.Npow.y);
	float p3 = p.Nprev.z < 0.01f ? 0.f : p.Nprev.z * pow( snoise(tuv, p.Nfreq.z+3.f, int(p.Noct.z), p.Npers.z), p.Npow.z);

	float m0 = p.Nnext2.x < 0.01f ? 0.f : p.Nnext2.x * pow( snoise(tuv, p.Nfreq2.x, int(p.Noct2.x), p.Npers2.x), p.Npow2.x);
	float m1 = p.Nnext2.y < 0.01f ? 0.f : p.Nnext2.y * pow( snoise(tuv, p.Nfreq2.y, int(p.Noct2.y), p.Npers2.y), p.Npow2.y);

	//  add noise
	//  +1, to next layer
	l1 += l0a * n0;  l0 *= 1.f-n0;
	l2 += l1a * n1;  l1 *= 1.f-n1;
	l3 += l2a * n2;  l2 *= 1.f-n2;
	//  -1, to prev
	l0 += l1a * p1;  l1 *= 1.f-p1;
	l1 += l2a * p2;  l2 *= 1.f-p2;
	l2 += l3a * p3;  l3 *= 1.f-p3;
	//  +2
	l2 += l0a * m0;  l0 *= 1.f-m0;
	l3 += l1a * m1;  l1 *= 1.f-m1;

	//  normalize  (sum = 1)
	l0 = clamp(l0, 0.0,1.0);
	l1 = clamp(l1, 0.0,1.0);
	l2 = clamp(l2, 0.0,1.0);
	l3 = clamp(l3, 0.0,1.0);  // fix white dots
	float ll = l0+l1+l2+l3;
	if (ll < 0.01f)  {  l0 = 1.f;  ll = l0+l1+l2+l3;  }  // fix black dots

	ll = 1/ll;  l0 *= ll;  l1 *= ll;  l2 *= ll;  l3 *= ll;  // norm
	return float4(l0, l1, l2, l3);
}
