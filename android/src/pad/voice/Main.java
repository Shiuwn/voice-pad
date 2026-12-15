package pad.voice;

import android.app.*;
import android.os.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.hardware.Camera;
import android.speech.*;
import android.view.*;
import android.widget.*;
import android.util.TypedValue;
import java.util.*;
import java.util.concurrent.*;
import java.util.function.Consumer;
import org.json.JSONObject;
import com.google.zxing.*;
import com.google.zxing.common.HybridBinarizer;
import static android.Manifest.permission.*;

public class Main extends Activity {
    int bg,card,mint,ink,muted,accent,border,warn,live;
    boolean night,connected;
    Button pairAction,options,editKeys;
    String[] icons={"undo","return","send","cancel","plus","paste","swap","phrase","all"};
    void palette(){
        night=(getResources().getConfiguration().uiMode&48)==32;
        bg=night?0xff101218:0xfff3f5fa;
        card=night?0xff1d212c:Color.WHITE;
        ink=night?0xfff4f6ff:0xff171e30;
        muted=night?0xffabb4ca:0xff57637b;
        accent=night?0xff9fb7ff:0xff294fc2;
        border=night?0xff303645:0xffdce2ef;
        mint=night?0xff70e3c1:0xff00725b;
        warn=night?0xffffbf83:0xff98460b;
        live=0xffbb3348;
        if(Build.VERSION.SDK_INT>=30){
            int flags=WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
            getWindow().getInsetsController().setSystemBarsAppearance(night?0:flags,flags);
        }else getWindow().getDecorView().setSystemUiVisibility(night?0:View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR|View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        getWindow().setStatusBarColor(bg);getWindow().setNavigationBarColor(bg);
    }
    final String[][] defaults={{"撤销","Cmd+Z"},{"换行","Shift+Enter"},{"发送","Enter"},{"取消","Esc"},{"新会话","Cmd+N"},{"粘贴","Cmd+V"},{"切换应用","Cmd+Tab"},{"继续","文本:继续执行，完成后验证。"},{"全选","Cmd+A"}};
    SharedPreferences pref;
    LinearLayout page;
    TextView device,status,profile;
    Button mic,mode;
    Button[] keys=new Button[9];
    EditText draft;
    Handler ui=new Handler(Looper.getMainLooper());
    ExecutorService worker=Executors.newSingleThreadExecutor();
    String pair,app="",group="",token;
    boolean active,polling,editing,automatic,hold=true,waiting,ready,stopRequested;
    int generation;
    SpeechRecognizer speech;
    Offline local;
    boolean listening(){return speech!=null||local!=null;}
    Camera camera;
    Dialog scanner;
    int dp(int n){return Math.round(getResources().getDisplayMetrics().density*n);}
    GradientDrawable shape(int c){
        GradientDrawable d=new GradientDrawable();d.setColor(c);d.setCornerRadius(dp(16));
        if(c==card)d.setStroke(Math.max(1,dp(1)),border);
        return d;
    }
    void skin(View v,int color){
        v.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(night?0x33ffffff:0x22092369),shape(color),shape(Color.WHITE)));
    }
    Symbol icon(String name,int color,int size){return new Symbol(name,color,dp(size),dp(size));}
    LinearLayout row(){
        LinearLayout l=new LinearLayout(this);l.setGravity(Gravity.CENTER_VERTICAL);page.addView(l,-1,-2);return l;
    }
    void add(LinearLayout l,View v,int height){
        LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(l==page?-1:0,-2,l==page?0:1);
        p.setMargins(dp(4),dp(4),dp(4),dp(4));l.addView(v,p);
        if(height>0)v.setMinimumHeight(dp(height));
    }
    void fit(View v,int width){
        LinearLayout.LayoutParams p=(LinearLayout.LayoutParams)v.getLayoutParams();
        p.width=width<0?-2:dp(width);p.weight=0;
    }
    TextView label(LinearLayout l,String s,int size,int color){
        TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);add(l,t,-1);return t;
    }
    Button button(LinearLayout l,String name,int height,View.OnClickListener click){
        Button b=new Button(this);b.setAllCaps(false);b.setText(name);b.setTextSize(15);b.setTextColor(ink);
        b.setStateListAnimator(null);b.setMinimumWidth(0);b.setMinWidth(0);b.setMinHeight(dp(height));
        b.setPadding(dp(6),dp(4),dp(6),dp(4));b.setGravity(Gravity.CENTER);skin(b,card);
        b.setOnClickListener(click);add(l,b,height);return b;
    }
    Button link(LinearLayout l,String s,View.OnClickListener click){
        Button b=button(l,s,48,click);skin(b,Color.TRANSPARENT);b.setTextColor(accent);fit(b,-1);return b;
    }
    void note(String text){status.setText(text);}
    void toast(String text){Toast.makeText(this,text,Toast.LENGTH_LONG).show();}
    void connection(boolean ok,String message){
        boolean updateHint=status!=null&&hint().equals(status.getText().toString());
        connected=ok;
        if(updateHint)note(hint());
        device.setText(message.replace("○  ",""));
        device.setTextColor(ok?mint:pair.isEmpty()?muted:warn);
        device.setCompoundDrawables(icon("mac",device.getCurrentTextColor(),21),null,null,null);
        pairAction.setText(pair.isEmpty()?"配对 Mac":ok?"管理":"重新配对");
    }
    void settings(){
        String[] entries={"离线中文识别","点击开始和结束录音","按 Mac 应用切换键盘","使用时保持亮屏"};
        boolean[] values={pref.getBoolean("offline",true),!hold,automatic,pref.getBoolean("awake",false)};
        new AlertDialog.Builder(this).setTitle("声键设置").setMultiChoiceItems(entries,values,(d,i,on)->{
            if(i==0)pref.edit().putBoolean("offline",on).apply();
            if(i==1){hold=!on;pref.edit().putBoolean("hold",hold).apply();}
            if(i==2){automatic=on;pref.edit().putBoolean("auto",on).apply();refresh();}
            if(i==3){page.setKeepScreenOn(on);pref.edit().putBoolean("awake",on).apply();}
            idle();note(hint());
        }).setPositiveButton("完成",null).show();
    }
    String hint(){return (pref.getBoolean("offline",true)?"离线中文":"系统识别")+"  ·  "+(connected?"自动填入，手动发送":"未连接时保存到草稿");}
    @Override public void onCreate(Bundle state){
        if((getResources().getConfiguration().uiMode&48)!=32)setTheme(android.R.style.Theme_Material_Light_NoActionBar);
        super.onCreate(state);
        pref=getSharedPreferences("voice",MODE_PRIVATE);pair=pref.getString("pair","");
        automatic=pref.getBoolean("auto",false);hold=pref.getBoolean("hold",true);
        getWindow().getDecorView();
        palette();
        ScrollView scroll=new ScrollView(this);scroll.setBackgroundColor(bg);scroll.setFillViewport(true);
        page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);scroll.addView(page);
        page.setOnApplyWindowInsetsListener((v,w)->{
            int pad=Math.max(dp(14),(getResources().getDisplayMetrics().widthPixels-dp(540))/2);
            v.setPadding(pad,w.getSystemWindowInsetTop()+dp(6),pad,w.getSystemWindowInsetBottom()+dp(16));return w;
        });
        setContentView(scroll);
        page.setKeepScreenOn(pref.getBoolean("awake",false));
        LinearLayout head=row();
        TextView title=label(head,"声键",25,ink);title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setCompoundDrawables(icon("brand",accent,25),null,null,null);title.setCompoundDrawablePadding(dp(10));
        options=link(head,"",v->settings());fit(options,48);options.setContentDescription("设置");
        options.setCompoundDrawables(icon("settings",ink,23),null,null,null);options.setPadding(dp(12),0,0,0);
        LinearLayout bar=row();bar.setBackground(shape(card));bar.setPadding(dp(10),0,dp(4),0);
        ((LinearLayout.LayoutParams)bar.getLayoutParams()).setMargins(dp(4),dp(4),dp(4),dp(10));
        device=label(bar,"",14,ink);device.setCompoundDrawablePadding(dp(9));
        pairAction=link(bar,"",v->pairMenu());
        connection(false,pair.isEmpty()?"尚未连接":"正在连接…");
        mic=button(page,"",154,v->{if(!listening())begin();else stop();});
        mic.setTypeface(Typeface.DEFAULT_BOLD);mic.setTextSize(23);mic.setTextColor(Color.WHITE);
        mic.setCompoundDrawables(null,new Symbol("mic",Color.WHITE,dp(Math.min(252,getResources().getConfiguration().screenWidthDp-70)),dp(36)),null,null);
        mic.setCompoundDrawablePadding(dp(12));mic.setPadding(0,dp(32),0,dp(30));
        mic.setOnTouchListener((v,e)->{
            if(!hold)return false;
            switch(e.getActionMasked()){
                case MotionEvent.ACTION_DOWN:v.getParent().requestDisallowInterceptTouchEvent(true);begin();break;
                case MotionEvent.ACTION_UP:stop();break;
                case MotionEvent.ACTION_CANCEL:cancelVoice();break;
            }
            return true;
        });
        LinearLayout feedback=row();
        status=label(feedback,hint(),14,muted);status.setMinHeight(dp(36));status.setGravity(Gravity.CENTER);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        mode=link(feedback,"取消录音",v->cancelVoice());mode.setTextColor(warn);
        LinearLayout controls=row();
        profile=label(controls,"",18,ink);profile.setTypeface(Typeface.DEFAULT_BOLD);
        editKeys=link(controls,"编辑",v->{editing=!editing;refresh();});
        for(int i=0;i<9;i++){
            final int index=i;
            LinearLayout l=i%3==0?row():(LinearLayout)page.getChildAt(page.getChildCount()-1);
            Button b=keys[i]=button(l,"",88,v->{if(editing)edit(index);else fire(index);});
            b.setOnLongClickListener(v->{edit(index);return true;});
            b.setCompoundDrawablePadding(dp(4));b.setPadding(dp(4),dp(10),dp(4),dp(10));
        }
        LinearLayout tools=row();
        TextView heading=label(tools,"草稿",18,ink);heading.setTypeface(Typeface.DEFAULT_BOLD);
        link(tools,"清空",v->{if(draft.length()>0)new AlertDialog.Builder(this).setMessage("清空当前草稿？").setPositiveButton("清空",(d,w)->draft.setText("")).setNegativeButton("取消",null).show();});
        draft=new EditText(this);draft.setHint("识别结果会保存在这里，也可手动输入");draft.setHintTextColor(muted);draft.setTextColor(ink);draft.setTextSize(16);
        draft.setContentDescription("语音草稿");draft.setMinLines(2);draft.setMaxLines(5);draft.setBackground(shape(card));draft.setPadding(dp(15),dp(14),dp(15),dp(14));add(page,draft,-1);
        draft.setText(state==null?"":state.getString("draft",""));
        LinearLayout bottom=row();button(bottom,"系统听写",50,v->systemVoice());button(bottom,"输入法语音",50,v->imeVoice());
        Button insert=button(bottom,"填入光标",50,v->{String s=draft.getText().toString();if(!s.isEmpty())send("text",s,null);else toast("草稿为空");});
        skin(insert,accent);insert.setTextColor(bg);
        idle();refresh();
    }
    @Override protected void onSaveInstanceState(Bundle state){
        state.putString("draft",draft.getText().toString());super.onSaveInstanceState(state);
    }
    void idle(){
        GradientDrawable g=new GradientDrawable(GradientDrawable.Orientation.TL_BR,new int[]{0xff3567e9,0xff4645cc});
        g.setCornerRadius(dp(22));
        mic.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x44ffffff),g,null));
        mic.setText(hold?"按住说话":"点击说话");mode.setVisibility(View.GONE);options.setEnabled(true);options.setAlpha(1);
    }
    String read(int i,int j){return pref.getString(group+"#"+i+"#"+j,defaults[i][j]);}
    void refresh(){
        group=automatic?app:"";
        profile.setText(editing?"选择要修改的按键":group.isEmpty()?"快捷键":group+" 快捷键");
        editKeys.setText(editing?"完成":"编辑");editKeys.setCompoundDrawablePadding(dp(5));
        editKeys.setCompoundDrawables(editing?null:icon("edit",accent,17),null,null,null);
        for(int i=0;i<9;i++){
            String action=read(i,1),name=read(i,0);
            boolean custom=!action.equals(defaults[i][1]);
            boolean send=action.equalsIgnoreCase("Enter");
            int color=send?accent:ink;
            Button b=keys[i];
            b.setCompoundDrawables(null,icon(editing?"edit":custom?"key":icons[i],editing?accent:color,21),null,null);
            String summary=action.startsWith("文本:")?"常用语":action.replace("Cmd+","⌘ ").replace("Shift+","⇧ ").replace("Ctrl+","⌃ ").replace("Alt+","⌥ ");
            android.text.SpannableString title=new android.text.SpannableString(name+"\n"+summary);
            title.setSpan(new android.text.style.ForegroundColorSpan(muted),name.length()+1,title.length(),33);
            title.setSpan(new android.text.style.RelativeSizeSpan(.82f),name.length()+1,title.length(),33);
            b.setText(title);b.setTextColor(color);
            skin(b,send?(night?0xff233456:0xffdfe8ff):card);
        }
    }
    void edit(int i){
        String prefix=group+"#"+i+"#";
        LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);form.setPadding(dp(18),0,dp(18),0);
        EditText name=new EditText(this),action=new EditText(this);name.setText(read(i,0));action.setText(read(i,1));form.addView(name);form.addView(action);
        new AlertDialog.Builder(this).setTitle("按键名称和动作").setMessage("例如 Cmd+Shift+P、Enter、Esc、Left、Alt+Tab，或输入「文本:继续执行」").setView(form)
        .setPositiveButton("保存",(d,w)->{
            String n=name.getText().toString().trim(),a=action.getText().toString().trim();
            if(n.isEmpty()||!(a.matches("(?i)((cmd|ctrl|alt|option|shift)\\+)*([a-z0-9=-]|enter|tab|esc|space|delete|left|right|up|down)")||(a.startsWith("文本:")&&a.length()>3))){toast("名称或按键格式无效");return;}
            pref.edit().putString(prefix+0,n).putString(prefix+1,a).apply();refresh();
        }).setNeutralButton("恢复默认",(d,w)->{pref.edit().remove(prefix+0).remove(prefix+1).apply();refresh();}).setNegativeButton("取消",null).show();
    }
    void fire(int i){
        String a=read(i,1);
        if(a.startsWith("文本:"))send("text",a.substring(3),null);else send("key",a,null);
    }
    void request(String op,String value,String id,Consumer<JSONObject> done){
        String p=pair;
        String expected=automatic && (op.equals("key") || op.equals("text")) && !app.isEmpty()?app:null;
        worker.execute(()->{
            JSONObject reply=null;
            Link client=null;
            String failure="配对信息无效，请重新扫码";
            try{
                JSONObject json=new JSONObject().put("op",op).put("value",value).put("token",id).put("target",expected);
                client=new Link(p);
                reply=new JSONObject(client.send(json.toString(),39681));
            }catch(Exception error){if(client!=null)failure=client.diagnosis(error);}
            String problem=failure;
            JSONObject r=reply;
            ui.post(()->{
                if(!p.equals(pair)||isDestroyed())return;
                if(r!=null&&r.has("app")){app=r.optString("app");connection(true,"已连接 · "+app);if(!editing&&!group.equals(automatic?app:""))refresh();}
                else connection(false,r==null?problem:r.optString("error"));
                done.accept(r);
            });
        });
    }
    void send(String op,String s,String id){
        if(pair.isEmpty()){pairMenu();return;}
        if(waiting||listening()){note("请先结束录音或等待上次操作完成");return;}
        waiting=true;note("正在发送…");
        request(op,s,id,r->{waiting=false;note(r==null?"未收到确认，请检查 Mac 后再重试":r.has("error")?r.optString("error"):"已发送到 "+app);});
    }
    Runnable poll=new Runnable(){public void run(){
        if(!active)return;
        if(!polling&&!pair.isEmpty()&&!waiting&&!listening()){polling=true;request("status","",null,r->polling=false);}
        ui.postDelayed(this,3000);
    }};
    @Override protected void onResume(){super.onResume();active=true;ui.post(poll);}
    @Override protected void onPause(){active=false;ui.removeCallbacks(poll);cancelVoice();if(scanner!=null)scanner.dismiss();super.onPause();}
    @Override protected void onDestroy(){worker.shutdownNow();super.onDestroy();}
    void cancelVoice(){if(listening()){finishSpeech();note("录音已取消");}}
    void finishSpeech(){
        generation++;if(local!=null){local.cancel=true;local=null;}
        SpeechRecognizer old=speech;speech=null;if(old!=null)old.destroy();idle();
    }
    void stop(){if(listening()&&!stopRequested){stopRequested=true;mic.setText("识别中…");if(local!=null)local.stop=true;else if(ready)speech.stopListening();}}
    void imeVoice(){
        if(listening())cancelVoice();
        note("点键盘上的麦克风，说完后点「填入当前光标」");
        draft.requestFocus();
        draft.setSelection(draft.length());
        draft.post(()->{
            ((android.view.inputmethod.InputMethodManager)getSystemService(INPUT_METHOD_SERVICE)).showSoftInput(draft,0);
            draft.requestRectangleOnScreen(new Rect(0,0,draft.getWidth(),draft.getHeight()+dp(60)));
        });
    }
    void systemVoice(){
        if(listening())cancelVoice();
        try{
            Intent intent=new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_PROMPT,"说完后文字会放入草稿");
            startActivityForResult(intent,37);
        }catch(ActivityNotFoundException|SecurityException unavailable){
            toast("没有可用的系统听写，请使用输入法的麦克风");imeVoice();
        }
    }
    @Override protected void onActivityResult(int code,int result,Intent data){
        super.onActivityResult(code,result,data);
        if(code!=37)return;
        ArrayList<String> a=data==null?null:data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
        if(result!=RESULT_OK||a==null||a.isEmpty()){note("听写未返回文字，可改用「输入法语音」");return;}
        draft.setText(a.get(0));note("已存入草稿，确认后点「填入当前光标」");
    }
    String speechError(int e){
        switch(e){
            case 1:case 2:return "语音服务联网失败，可改用输入法语音";
            case 3:return "麦克风录音失败，检查是否被占用";
            case 4:case 11:return "系统语音服务不可用，请切换输入法语音";
            case 5:return "语音服务启动或停止失败，请试系统听写";
            case 6:case 7:return "没听清，请等显示正在听再说话";
            case 8:return "识别服务正忙，请稍后重试";
            case 9:return "请在应用权限中允许麦克风";
            case 10:return "请求过多，请稍后再试";
            case 12:case 13:return "未支持中文或缺少中文语音包，请试系统听写";
            default:return "识别服务异常，请试输入法语音";
        }
    }
    void begin(){
        if(waiting||listening())return;
        if(checkSelfPermission(RECORD_AUDIO)!=0){requestPermissions(new String[]{RECORD_AUDIO},1);return;}
        boolean offline=pref.getBoolean("offline",true);
        if(!offline&&!SpeechRecognizer.isRecognitionAvailable(this)){note("系统没有语音服务，请点「输入法语音」");return;}
        int g=++generation;token=null;ready=false;stopRequested=false;
        mic.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS);
        skin(mic,live);mode.setVisibility(View.VISIBLE);options.setEnabled(false);options.setAlpha(.45f);mic.setText("准备中…");note("等待麦克风就绪");
        if(!pair.isEmpty())request("begin","",null,r->{if(g==generation&&r!=null)token=r.optString("token",null);});
        if(offline){
            note("首次需加载模型，请等显示正在听");
            local=new Offline();
            local.start(getApplicationContext(),
                ()->ui.post(()->{if(g==generation&&!stopRequested){mic.setText(hold?"正在听 · 松开结束":"正在听 · 点击结束");note("离线识别中");}}),
                text->ui.post(()->{if(g==generation){finishSpeech();recognized(text);}}),
                error->ui.post(()->{if(g==generation){finishSpeech();note(error);}}));
            return;
        }
        try {
        speech=SpeechRecognizer.createSpeechRecognizer(this);
        speech.setRecognitionListener(new RecognitionListener(){
            public void onReadyForSpeech(Bundle b){if(g!=generation)return;ready=true;if(stopRequested)speech.stopListening();else{mic.setText(hold?"正在听 · 松开结束":"正在听 · 点击结束");note("识别完成后自动填入，不自动回车");}}
            public void onBeginningOfSpeech(){}
            public void onRmsChanged(float f){}
            public void onBufferReceived(byte[] a){}
            public void onEndOfSpeech(){if(g==generation){stopRequested=true;mic.setText("识别中…");}}
            public void onError(int e){if(g==generation){finishSpeech();note(speechError(e)+" ("+e+")");}}
            public void onResults(Bundle b){
                if(g!=generation)return;
                ArrayList<String> a=b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                finishSpeech();
                if(a==null||a.isEmpty()){note("未识别到文字");return;}
                recognized(a.get(0));
            }
            public void onPartialResults(Bundle b){if(g!=generation)return;ArrayList<String>a=b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);if(a!=null&&!a.isEmpty())note(a.get(0));}
            public void onEvent(int t,Bundle b){}
        });
        Intent i=new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE,"zh-CN").putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS,true);
        speech.startListening(i);
        } catch(RuntimeException e) {finishSpeech();note("无法启动识别，请试输入法语音");return;}
        ui.postDelayed(()->{if(g==generation){finishSpeech();note("识别超时，请重试");}},120000);
    }
    void recognized(String text){
        draft.setText(text);
        if(token==null){note("已识别到草稿，连接 Mac 后可手动填入");return;}
        send("text",text,token);
    }
    void pairMenu(){
        if(waiting||listening())return;
        new AlertDialog.Builder(this).setTitle("连接 Mac").setItems(new String[]{"扫码配对","手动输入配对串","断开并忘记"},(d,w)->{
            if(w==0){if(checkSelfPermission(CAMERA)!=0)requestPermissions(new String[]{CAMERA},2);else scan();}
            else if(w==1){EditText e=new EditText(this);e.setHint("粘贴 Mac 显示的配对串");e.setInputType(129);
                new AlertDialog.Builder(this).setTitle("手动配对").setView(e).setPositiveButton("连接",(a,b)->connect(e.getText().toString().trim())).setNegativeButton("取消",null).show();}
            else connect("");
        }).show();
    }
    void connect(String value){
        try{if(!value.isEmpty())new Link(value);}catch(Exception e){toast("配对串无效");return;}
        pair=value;pref.edit().putString("pair",value).apply();app="";refresh();polling=false;
        connection(false,value.isEmpty()?"已断开":"正在连接…");ui.removeCallbacks(poll);ui.post(poll);
    }
    @Override public void onRequestPermissionsResult(int code,String[] p,int[] r){
        if(r.length==0||r[0]!=0){toast("权限未开启");return;}
        if(code==2)scan();else toast("已授权，请再次开始说话");
    }
    void scan(){
        scanner=new Dialog(this);SurfaceView surface=new SurfaceView(this);scanner.setContentView(surface);
        scanner.setOnDismissListener(d->release());
        surface.getHolder().addCallback(new SurfaceHolder.Callback(){
            public void surfaceChanged(SurfaceHolder h,int f,int w,int t){}
            public void surfaceDestroyed(SurfaceHolder h){release();}
            public void surfaceCreated(SurfaceHolder h){
                try{
                    camera=Camera.open();camera.setDisplayOrientation(90);
                    Camera.Parameters params=camera.getParameters();
                    if(params.getSupportedFocusModes().contains("continuous-picture"))params.setFocusMode("continuous-picture");
                    camera.setParameters(params);camera.setPreviewDisplay(h);camera.startPreview();
                    camera.setOneShotPreviewCallback(new Camera.PreviewCallback(){
                        public void onPreviewFrame(byte[] bytes,Camera c){
                            if(camera!=c)return;
                            Camera.Size size=c.getParameters().getPreviewSize();
                            try{
                                PlanarYUVLuminanceSource source=new PlanarYUVLuminanceSource(bytes,size.width,size.height,0,0,size.width,size.height,false);
                                String result=new com.google.zxing.qrcode.QRCodeReader().decode(new BinaryBitmap(new HybridBinarizer(source))).getText();
                                scanner.dismiss();connect(result);
                            }catch(Exception ignored){ui.postDelayed(()->{if(camera==c)c.setOneShotPreviewCallback(this);},180);}
                        }
                    });
                }catch(Exception e){scanner.dismiss();toast("相机不可用，请手动配对");}
            }
        });
        scanner.show();scanner.getWindow().setLayout(-1,-1);
    }
    void release(){if(camera!=null){camera.stopPreview();camera.release();camera=null;}}
}
