# picture -> height map (0 = wall, 1 = nearest) with Depth Anything V2 small
import sys,numpy as np,cv2,onnxruntime as ort
src,out=sys.argv[1:3]
im=cv2.cvtColor(cv2.imread(src),cv2.COLOR_BGR2RGB); h,w=im.shape[:2]
s=ort.InferenceSession("dl/depth.onnx",providers=["CPUExecutionProvider"])
def run(a,long=1022):
    k=long/max(a.shape[:2]); H=int(round(a.shape[0]*k/14))*14; W=int(round(a.shape[1]*k/14))*14
    x=(cv2.resize(a,(W,H),interpolation=cv2.INTER_AREA)/255.-[.485,.456,.406])/[.229,.224,.225]
    return s.run(None,{s.get_inputs()[0].name:x.transpose(2,0,1)[None].astype(np.float32)})[0][0]
d=cv2.resize(run(im),(w,h),interpolation=cv2.INTER_CUBIC)
d=(d-d.min())/(d.max()-d.min()); np.save(out,d.astype(np.float32)); cv2.imwrite(out+".png",(d*255).astype(np.uint8))
print(src,w,h)
