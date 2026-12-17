# relief.py picture depth.npy out_name x0 x1 y0 y1 sky_thr near_clip : cuts the building out, writes art/<name>.jpg + art/<name>_h.png
import sys,numpy as np,cv2
src,dep,name=sys.argv[1:4]; x0,x1,y0,y1=map(int,sys.argv[4:8]); sky=float(sys.argv[8]); lo,hi=float(sys.argv[9]),float(sys.argv[10])
im=cv2.imread(src); d=np.load(dep)
im=im[y0:y1,x0:x1]; d=d[y0:y1,x0:x1]
mask=(d>sky).astype(np.uint8)
n,lab,st,_=cv2.connectedComponentsWithStats(mask); big=st[1:,4].argmax()+1; mask=(lab==big).astype(np.uint8)
inv=1-mask; n,lab,st,_=cv2.connectedComponentsWithStats(inv)          # only the sky that touches the top edge is cut away
keep=np.ones_like(mask); 
for k in set(lab[0])-{0}:
    if inv[0][lab[0]==k].any(): keep[lab==k]=0
h=np.clip((d-lo)/(hi-lo),0,1)
f=1
if im.shape[1]<2600:
    f=2600/im.shape[1]; im=cv2.resize(im,None,fx=f,fy=f,interpolation=cv2.INTER_LANCZOS4)
    im=np.clip(im+0.7*(im.astype(float)-cv2.GaussianBlur(im,(0,0),2.0)),0,255).astype(np.uint8)
W=1400; H=int(im.shape[0]*W/im.shape[1])
h=cv2.resize(h.astype(np.float32),(W,H),interpolation=cv2.INTER_AREA); m=cv2.GaussianBlur(cv2.resize(keep.astype(np.float32),(W,H),interpolation=cv2.INTER_AREA),(0,0),0.8)
h=cv2.bilateralFilter(h,7,0.08,4)
out=np.zeros((H,W,3),np.uint8); out[...,2]=h*255; out[...,1]=np.clip(m,0,1)*255
A="../WindChime_Myth/art/"; cv2.imwrite(A+name+".jpg",im,[1,93]); cv2.imwrite(A+name+"_h.png",out); cv2.imwrite(name+"_look.jpg",np.hstack([cv2.resize(im,(W,H)),out]))
print(name,im.shape,"w/h",im.shape[1]/im.shape[0])
