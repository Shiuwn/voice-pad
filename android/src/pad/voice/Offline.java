package pad.voice;
import android.content.Context;
import android.media.*;
import org.vosk.*;
import org.json.JSONObject;
import java.io.*;
import java.util.zip.*;
import java.util.concurrent.*;
import java.util.function.Consumer;

final class Offline {
    private static final ExecutorService pool=Executors.newSingleThreadExecutor();
    private static Model model;
    volatile boolean stop,cancel;
    static Model load(Context app)throws Exception {
        if(model!=null)return model;
        File root=app.getFilesDir();
        File marker=new File(root,"cn-022.ready");
        if(!marker.exists()){
            try(ZipInputStream in=new ZipInputStream(app.getAssets().open("cn.zip"))){
                byte[] buf=new byte[65536];
                for(ZipEntry e;(e=in.getNextEntry())!=null;){
                    if(e.isDirectory())continue;
                    File f=new File(root,e.getName());
                    if(!f.getCanonicalPath().startsWith(root.getCanonicalPath()+"/"))throw new IOException();
                    f.getParentFile().mkdirs();
                    try(FileOutputStream out=new FileOutputStream(f)){
                        int n;while((n=in.read(buf))>0)out.write(buf,0,n);
                    }
                }
            }
            marker.createNewFile();
        }
        return model=new Model(new File(root,"vosk-model-small-cn-0.22").getPath());
    }
    static String text(String json)throws Exception{return new JSONObject(json).optString("text").replace(" ","");}
    void start(Context app,boolean mac,Runnable ready,Consumer<String> result,Consumer<String> error){
        pool.execute(()->{
            if(cancel)return;
            String problem="离线模型加载失败，可改用系统听写";
            try(Recognizer rec=mac?null:new Recognizer(load(app),16000)){
                if(cancel)return;
                if(stop){error.accept("请等显示正在听再说话，离线模型已就绪");return;}
                problem="录音失败，请检查麦克风权限和占用";
                int min=AudioRecord.getMinBufferSize(16000,16,2);
                AudioRecord mic=new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,16000,16,2,Math.max(32000,min*2));
                StringBuilder s=new StringBuilder();
                ByteArrayOutputStream pcm=new ByteArrayOutputStream();
                try {
                    mic.startRecording();
                    if(mic.getRecordingState()!=AudioRecord.RECORDSTATE_RECORDING)throw new IOException();
                    ready.run();
                    short[] samples=new short[1600];
                    int total=0;
                    while(!stop&&!cancel&&total<16000*120){
                        int n=mic.read(samples,0,samples.length);
                        if(n<=0)throw new IOException();
                        total+=n;
                        if(mac){
                            java.nio.ByteBuffer buf=java.nio.ByteBuffer.allocate(n*2).order(java.nio.ByteOrder.LITTLE_ENDIAN);
                            buf.asShortBuffer().put(samples,0,n);pcm.write(buf.array());
                        }else if(rec.acceptWaveForm(samples,n))s.append(text(rec.getResult()));
                    }
                }finally{mic.release();}
                if(cancel)return;
                if(mac){
                    if(pcm.size()<3200)error.accept("录音过短");else result.accept(java.util.Base64.getEncoder().encodeToString(pcm.toByteArray()));
                    return;
                }
                s.append(text(rec.getFinalResult()));
                if(s.length()==0)error.accept("没听清，请等显示正在听再说话");
                else result.accept(s.toString());
            }catch(Exception|LinkageError e){error.accept(problem);}
        });
    }
}
