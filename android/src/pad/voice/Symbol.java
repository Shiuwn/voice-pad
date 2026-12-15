package pad.voice;
import android.graphics.*;
import android.graphics.drawable.Drawable;

/** Stroke icons use the same 24-unit grid at every density. */
final class Symbol extends Drawable {
    final String id;
    final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
    Symbol(String name,int color,int w,int h){
        id=name;setBounds(0,0,w,h);
        p.setColor(color);p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(1.85f);
        p.setStrokeCap(Paint.Cap.ROUND);p.setStrokeJoin(Paint.Join.ROUND);
    }
    void line(Canvas c,float... points){
        Path path=new Path();path.moveTo(points[0],points[1]);
        for(int i=2;i<points.length;i+=2)path.lineTo(points[i],points[i+1]);
        c.drawPath(path,p);
    }
    public void draw(Canvas c){
        Rect b=getBounds();c.save();c.translate(b.exactCenterX(),b.exactCenterY());
        float scale=b.height()/24f;c.scale(scale,scale);c.translate(-12,-12);
        switch(id){
            case "mic":
                int[] wave={2,6,10,5,3,8,14,18,10,5,8,12,6,3,7,5,2};
                for(int sign:new int[]{1,-1})for(int i=0;i<wave.length;i++){
                    float x=12+sign*(22+i*3.25f);
                    if((Math.abs(x-12)+1)*scale>b.width()/2f)continue;
                    p.setAlpha(190-i*8);line(c,x,12-wave[i]*.5f,x,12+wave[i]*.5f);
                }
                p.setAlpha(255);c.drawRoundRect(8.5f,2,15.5f,14,4,4,p);
                c.drawArc(5,4,19,18,0,180,false,p);line(c,12,18,12,22);break;
            case "brand":
                p.setStrokeWidth(2.9f);
                int[] levels={5,13,20,10,5};
                for(int i=0;i<5;i++)line(c,2+i*5,12-levels[i]*.5f,2+i*5,12+levels[i]*.5f);break;
            case "settings":
                for(int i=0;i<3;i++){int y=5+7*i,x=i==1?16:8;line(c,3,y,x-2.4f,y);line(c,x+2.4f,y,21,y);c.drawCircle(x,y,2.4f,p);}break;
            case "mac": c.drawRoundRect(2,3,22,17,2,2,p);line(c,12,17,12,21);line(c,8,21,16,21);break;
            case "edit":line(c,3,21,4,16,17,3,21,7,8,20,3,21);line(c,14,6,18,10);break;
            case "undo":line(c,8,4,3,9,8,14);line(c,3,9,15,9);c.drawArc(10,9,21,20,270,180,false,p);line(c,15,20,10,20);break;
            case "return":line(c,20,5,20,14,4,14);line(c,9,9,4,14,9,19);break;
            case "send":line(c,3,10,21,3,14,21,11,13,3,10);line(c,11,13,21,3);break;
            case "cancel":c.drawCircle(12,12,9,p);line(c,9,9,15,15);line(c,9,15,15,9);break;
            case "plus":c.drawRoundRect(3,3,21,21,5,5,p);line(c,8,12,16,12);line(c,12,8,12,16);break;
            case "paste":c.drawRoundRect(8,2,16,6,1,1,p);line(c,8,4,4,4,4,21,20,21,20,4,16,4);line(c,8,11,16,11);line(c,8,15,13,15);break;
            case "swap":line(c,3,8,20,8,16,4);line(c,21,16,4,16,8,20);break;
            case "phrase":line(c,3,4,21,4,21,17,10,17,5,21,5,17,3,17,3,4);line(c,7,9,17,9);line(c,7,12,13,12);break;
            case "all":for(int i=0;i<4;i++){line(c,3,8,3,3,8,3);c.rotate(90,12,12);}c.drawRoundRect(8,8,16,16,1,1,p);break;
            case "key":c.drawRoundRect(3,4,21,20,4,4,p);line(c,8,15,16,15);break;
            case "down":line(c,7,10,12,15,17,10);break;
        }
        c.restore();
    }
    public int getOpacity(){return PixelFormat.TRANSLUCENT;}
    public void setAlpha(int a){p.setAlpha(a);}
    public void setColorFilter(ColorFilter f){p.setColorFilter(f);}
}
