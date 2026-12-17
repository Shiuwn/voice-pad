package pad.voice;

import static pad.voice.Language.tr;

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
    boolean night,connected,windows;
    AlertDialog settingsDialog;
    Runnable updateSettings;
    boolean windowsWhisper;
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
    String[][] defaults;
    String[] engines;
    void loadLabels(){
        defaults=new String[][]{{tr("撤销", "Undo"),"Cmd+Z"},{tr("换行", "New line"),"Shift+Enter"},{tr("发送", "Send"),"Enter"},{tr("取消", "Cancel"),"Esc"},{tr("新会话", "New chat"),"Cmd+N"},{tr("粘贴", "Paste"),"Cmd+V"},{tr("切换应用", "Switch apps"),"Cmd+Tab"},{tr("继续", "Continue"),tr("文本:继续执行，完成后验证。", "text:Continue, then verify the result.")},{tr("全选", "Select all"),"Cmd+A"}};
        engines=new String[]{tr("Vosk Small · 手机离线中文", "Vosk Small · Offline Chinese"),tr("系统语音识别", "System dictation"),tr("WhisperKit · Mac 离线", "WhisperKit · Offline on Mac")};
    }
    SharedPreferences pref;
    LinearLayout page;
    TextView device,status,profile;
    Button mic,mode,more,enter;
    LinearLayout dock;
    boolean autoSend,leftSide,whisperReady,supportsSubmit,released;
    String pendingVoice;
    int focusSession;
    boolean awaitingFocus;
    String focusError;
    int engine;
    LinearLayout grid;
    boolean expanded;
    void expand(boolean show){expanded=show;refresh();}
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
        if(settingsDialog!=null&&settingsDialog.isShowing())updateSettings.run();
        device.setText(message.replace("○  ",""));
        device.setTextColor(ok?mint:pair.isEmpty()?muted:warn);
        device.setCompoundDrawables(icon("mac",device.getCurrentTextColor(),21),null,null,null);
        pairAction.setText(pair.isEmpty()?tr("配对电脑", "Pair computer"):ok?tr("管理", "Manage"):tr("重新配对", "Pair again"));
    }
    // Selecting desktop transcription only authorizes the current pairing.
    void resetDesktopOptions(){
        if(settingsDialog!=null)settingsDialog.dismiss();
        cancelVoice();
        if(engine==2){
            engine=0;
            toast(tr("配对已变更。已切换为手机离线中文识别，请在设置中重新选择电脑转写。",
                     "Pairing changed. Using offline Chinese. Select desktop transcription again in Settings."));
        }else if(autoSend){
            toast(tr("配对已变更，已关闭自动回车。","Pairing changed. Auto-send is now off."));
        }
        autoSend=false;
    }
    void saveReceiver(){
        pref.edit().putString("pair",pair).putBoolean("windows",windows)
            .putBoolean("autoSend",autoSend).putInt("engine",engine).apply();
        layoutDock();
    }
    void receiverStatus(JSONObject r){
        boolean valid=r!=null&&r.has("app");
        boolean change=valid&&windows!="windows".equalsIgnoreCase(r.optString("platform"));
        boolean updateHint=hint().contentEquals(status.getText());
        if(change){
            resetDesktopOptions();
            windows=!windows;
        }
        windowsWhisper=valid&&"whisper.cpp".equals(r.optString("whisperEngine"));
        whisperReady=valid&&(!windows||windowsWhisper)&&"1".equals(r.optString("whisper"));
        supportsSubmit=valid&&"1".equals(r.optString("submit"));
        if(change)saveReceiver();
        else if(updateHint)note(hint());
    }
    String whisperStatus(){
        if(!connected)return tr("请先连接电脑","Connect a computer first");
        if(windows&&!windowsWhisper)return tr("请更新 Windows 接收端以使用 Whisper","Update the Windows receiver to use Whisper");
        if(whisperReady)return tr("模型已就绪","Model ready");
        return windows?tr("请在 Windows 声键主窗口选择并下载 Whisper 模型","Choose and download a Whisper model in the Windows receiver window"):
            tr("请在 Mac 声键菜单下载 WhisperKit 模型","Download the WhisperKit model from the Mac menu");
    }
    void layoutDock(){
        hold=autoSend||pref.getBoolean("hold",true);
        dock.removeView(enter);
        dock.addView(enter,leftSide?0:1);
        enter.setVisibility(autoSend?View.GONE:View.VISIBLE);
        idle();refresh();note(hint());
    }
    CheckBox toggle(LinearLayout box,String name,boolean checked){
        CheckBox v=new CheckBox(this);v.setText(name);v.setMinHeight(dp(48));v.setChecked(checked);box.addView(v,-1,-2);return v;
    }
    String speechLanguage(){return pref.getString("speechLang",Language.chinese()?"zh":"en");}
    String speechTag(){return speechLanguage().equals("zh")?"zh-CN":"en-US";}
    Vocabulary vocabulary(){return new Vocabulary(pref.getString("vocabulary",""));}
    final class VocabularyEditor extends LinearLayout implements android.text.TextWatcher {
        final EditText input=new EditText(Main.this);
        final TextView counter=new TextView(Main.this);
        Vocabulary value=vocabulary();
        boolean desktop;
        VocabularyEditor(){
            super(Main.this);
            setOrientation(VERTICAL);
            LinearLayout header=new LinearLayout(Main.this);
            header.setGravity(Gravity.CENTER_VERTICAL);
            addView(header);
            TextView title=label(header,tr("自定义词库","Custom vocabulary"),16,accent);
            input.setId(View.generateViewId());
            title.setLabelFor(input.getId());
            link(header,tr("清空","Clear"),v->input.setText(""));
            TextView help=new TextView(Main.this);
            help.setText(tr("每行一个词，保存在手机上。仅在电脑转写时随录音加密发给配对电脑，作为识别提示，不会强制替换文字。",
                "One term per line. Saved on this phone. Only desktop transcription sends terms with encrypted audio to the paired computer. They guide recognition without replacing text."));
            help.setTextSize(14);help.setTextColor(muted);addView(help);
            input.setHint("Vibe Key Mobile\nWhisperKit");input.setTextSize(16);
            input.setMinLines(3);input.setGravity(Gravity.TOP|Gravity.START);
            input.setText(value.lines);input.addTextChangedListener(this);
            addView(input);
            counter.setTextSize(14);
            counter.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
            addView(counter);
        }
        void update(boolean visible){
            desktop=visible;
            // Keep invalid text and its explanation visible even after switching engines.
            setVisibility(desktop||!value.valid()?VISIBLE:GONE);
            String count=value.bytes+" / "+Vocabulary.LIMIT+tr(" 字节"," bytes");
            String error=value.unsafe?tr("请移除 <| 或控制字符。","Remove <| or control characters. "):
                !value.valid()?tr("词库超限，请删减。","Shorten the vocabulary. "):"";
            counter.setTextColor(value.valid()?muted:warn);
            counter.setText(error+count);
            if(settingsDialog!=null&&settingsDialog.isShowing())
                settingsDialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(value.valid());
        }
        public void beforeTextChanged(CharSequence s,int start,int count,int after){}
        public void onTextChanged(CharSequence s,int start,int before,int count){}
        public void afterTextChanged(android.text.Editable s){
            value=new Vocabulary(s.toString());
            update(desktop);
        }
    }
    void settings(){
        if(waiting||listening()||pendingVoice!=null)return;
        ScrollView sc=new ScrollView(this);
        LinearLayout box=new LinearLayout(this);box.setOrientation(LinearLayout.VERTICAL);box.setPadding(dp(22),dp(8),dp(22),dp(8));sc.addView(box);
        TextView language=new TextView(this);language.setText(tr("界面语言","App language"));language.setTextColor(accent);box.addView(language);
        Spinner uiLocale=new Spinner(this);uiLocale.setId(View.generateViewId());language.setLabelFor(uiLocale.getId());
        ArrayAdapter<String> choices=new ArrayAdapter<>(this,android.R.layout.simple_spinner_item,Language.names());
        choices.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        uiLocale.setAdapter(choices);uiLocale.setSelection(Math.max(0,Language.codes.indexOf(chosenLanguage())));
        uiLocale.setMinimumHeight(dp(48));box.addView(uiLocale);
        TextView title=new TextView(this);title.setText(tr("语音识别", "Dictation"));title.setTextColor(accent);box.addView(title);
        RadioGroup pick=new RadioGroup(this);box.addView(pick);
        for(int i=0;i<engines.length;i++){
            RadioButton radio=new RadioButton(this);radio.setId(100+i);radio.setText(i==2&&windows?tr("Whisper · Windows 离线","Whisper · Offline on Windows"):engines[i]);radio.setMinHeight(dp(46));pick.addView(radio);
        }
        pick.check(100+engine);
        TextView desc=new TextView(this);desc.setTextColor(muted);desc.setTextSize(13);box.addView(desc);
        TextView languageTitle=new TextView(this);
        languageTitle.setText(tr("听写语言（系统和电脑）","Dictation language (system and desktop)"));
        languageTitle.setTextColor(accent);box.addView(languageTitle);
        RadioGroup languages=new RadioGroup(this);languages.setOrientation(LinearLayout.HORIZONTAL);box.addView(languages);
        RadioButton zh=new RadioButton(this),en=new RadioButton(this);
        zh.setText("中文");en.setText("English");zh.setId(301);en.setId(302);
        for(RadioButton voiceLanguage:new RadioButton[]{zh,en})languages.addView(voiceLanguage,new LinearLayout.LayoutParams(0,dp(48),1));
        languages.check(speechLanguage().equals("zh")?301:302);
        VocabularyEditor editor=new VocabularyEditor();box.addView(editor);
        CheckBox auto=toggle(box,tr("松开自动发送（回车）", "Auto-send on release (Enter)"),autoSend);
        if(windows)auto.setVisibility(View.GONE);
        TextView caution=new TextView(this);caution.setText(tr("在终端中，回车可能直接执行命令。", "Enter may run commands in a terminal."));caution.setTextColor(warn);box.addView(caution);
        TextView sideTitle=new TextView(this);sideTitle.setText(tr("发送键位置", "Send button position"));sideTitle.setTextColor(accent);box.addView(sideTitle);
        RadioGroup sides=new RadioGroup(this);sides.setOrientation(LinearLayout.HORIZONTAL);box.addView(sides);
        RadioButton left=new RadioButton(this),right=new RadioButton(this);
        left.setText(tr("左侧", "Left"));right.setText(tr("右侧", "Right"));left.setId(201);right.setId(202);
        for(RadioButton side:new RadioButton[]{left,right})sides.addView(side,new LinearLayout.LayoutParams(0,dp(48),1));
        sides.check(leftSide?201:202);
        CheckBox tap=toggle(box,tr("点击开始和结束录音", "Tap to start and stop recording"),!pref.getBoolean("hold",true));
        CheckBox apps=toggle(box,tr("跟随电脑上的应用切换快捷键", "Switch shortcuts by desktop app"),automatic);
        CheckBox awake=toggle(box,tr("使用时保持亮屏", "Keep screen on"),pref.getBoolean("awake",false));
        updateSettings=()->{
            int i=pick.getCheckedRadioButtonId()-100;
            desc.setText(i==0?tr("使用手机内置中文模型。", "Uses the built-in Chinese model."):
                i==1?tr("系统识别服务可能联网。", "System dictation may use the network."):
                whisperStatus()+tr("。录音将加密发送到配对的电脑，在电脑上离线转写。",
                    ". Audio is encrypted and sent to the paired computer for offline transcription."));
            editor.update(i==2);
            sides.setVisibility(auto.isChecked()?View.GONE:View.VISIBLE);sideTitle.setVisibility(sides.getVisibility());
            tap.setVisibility(auto.isChecked()?View.GONE:View.VISIBLE);
            caution.setVisibility(auto.isChecked()?View.VISIBLE:View.GONE);
        };
        pick.setOnCheckedChangeListener((g,id)->updateSettings.run());auto.setOnCheckedChangeListener((v,on)->updateSettings.run());updateSettings.run();
        settingsDialog=new AlertDialog.Builder(this).setTitle(tr("声键设置", "Settings")).setView(sc).setPositiveButton(tr("完成", "Done"),(d,w)->{
            engine=pick.getCheckedRadioButtonId()-100;leftSide=left.isChecked();autoSend=auto.isChecked();automatic=apps.isChecked();
            pref.edit().putString("vocabulary",editor.value.lines).putString("speechLang",zh.isChecked()?"zh":"en").putInt("engine",engine).putBoolean("left",leftSide).putBoolean("autoSend",autoSend)
                .putBoolean("hold",!tap.isChecked()).putBoolean("auto",automatic).putBoolean("awake",awake.isChecked()).apply();
            page.setKeepScreenOn(awake.isChecked());layoutDock();
            chooseLanguage(Language.codes.get(uiLocale.getSelectedItemPosition()));
        }).setNegativeButton(tr("取消", "Cancel"),null).show();
    }
    String hint(){
        if(engine==2&&(!connected||!whisperReady))return whisperStatus();
        String name=engine==0?"Vosk":engine==1?tr("系统识别","System"):windows?"Whisper":"WhisperKit";
        return name+"  ·  "+(!connected?tr("未连接电脑，识别结果保留在草稿","Disconnected · Transcript stays in draft"):
            autoSend?tr("松开后自动回车","Enter on release"):tr("自动填入，手动发送","Insert, then send manually"));
    }
    @Override protected void attachBaseContext(Context base){
        if(Build.VERSION.SDK_INT<33){
            String tag=base.getSharedPreferences("voice",MODE_PRIVATE).getString("uiLanguage","");
            if(!tag.isEmpty()){
                android.content.res.Configuration config=new android.content.res.Configuration(base.getResources().getConfiguration());
                config.setLocale(Locale.forLanguageTag(tag));
                base=base.createConfigurationContext(config);
            }
        }
        super.attachBaseContext(base);
        LocaleList locales=base.getResources().getConfiguration().getLocales();
        if(Build.VERSION.SDK_INT>=33){
            // Android may prioritize an XML resource fallback over our TSV translations.
            LocaleManager manager=base.getSystemService(LocaleManager.class);
            locales=manager.getApplicationLocales();
            if(locales.isEmpty())locales=manager.getSystemLocales();
        }
        try{
            Language.load(locales.get(0).getLanguage(),base.getAssets().open("ui.tsv"));
        }catch(java.io.IOException e){throw new IllegalStateException("Missing language catalog",e);}
        loadLabels();
    }
    String chosenLanguage(){
        if(Build.VERSION.SDK_INT<33)return pref.getString("uiLanguage","");
        LocaleList list=getSystemService(LocaleManager.class).getApplicationLocales();
        return list.isEmpty()?"":list.get(0).getLanguage();
    }
    void chooseLanguage(String code){
        if(code.equals(chosenLanguage()))return;
        if(Build.VERSION.SDK_INT>=33){
            getSystemService(LocaleManager.class).setApplicationLocales(
                LocaleList.forLanguageTags("zh".equals(code)?"zh-Hans":code));
        }else{
            pref.edit().putString("uiLanguage",code).apply();
            recreate();
        }
    }
    @Override public void onCreate(Bundle state){
        if((getResources().getConfiguration().uiMode&48)!=32)setTheme(android.R.style.Theme_Material_Light_NoActionBar);
        super.onCreate(state);
        pref=getSharedPreferences("voice",MODE_PRIVATE);pair=pref.getString("pair","");
        windows=pref.getBoolean("windows",false);
        automatic=pref.getBoolean("auto",false);autoSend=pref.getBoolean("autoSend",false);leftSide=pref.getBoolean("left",false);
        engine=pref.getInt("engine",pref.getBoolean("offline",Language.chinese())?0:1);
        getWindow().getDecorView();
        palette();
        ScrollView scroll=new ScrollView(this);scroll.setBackgroundColor(bg);scroll.setFillViewport(true);
        page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);scroll.addView(page);
        LinearLayout root=new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);root.setBackgroundColor(bg);
        root.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
        root.setOnApplyWindowInsetsListener((v,w)->{
            int pad=Math.max(dp(14),(getResources().getDisplayMetrics().widthPixels-dp(540))/2);
            v.setPadding(pad,w.getSystemWindowInsetTop()+dp(6),pad,w.getSystemWindowInsetBottom()+dp(6));return w;
        });
        setContentView(root);
        page.setKeepScreenOn(pref.getBoolean("awake",false));
        LinearLayout head=row();
        TextView title=label(head,Language.chinese()?"声键":"Vibe Key Mobile",25,ink);title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setCompoundDrawables(icon("brand",accent,25),null,null,null);title.setCompoundDrawablePadding(dp(10));
        options=link(head,"",v->settings());fit(options,48);options.setContentDescription(tr("设置", "Settings"));
        options.setCompoundDrawables(icon("settings",ink,23),null,null,null);options.setPadding(dp(12),0,0,0);
        LinearLayout bar=row();bar.setBackground(shape(card));bar.setPadding(dp(10),0,dp(4),0);
        ((LinearLayout.LayoutParams)bar.getLayoutParams()).setMargins(dp(4),dp(4),dp(4),dp(10));
        device=label(bar,"",14,ink);device.setCompoundDrawablePadding(dp(9));
        pairAction=link(bar,"",v->pairMenu());
        connection(false,pair.isEmpty()?tr("尚未连接", "Disconnected"):tr("正在连接…", "Connecting…"));
        LinearLayout controls=row();
        profile=label(controls,"",18,ink);profile.setTypeface(Typeface.DEFAULT_BOLD);
        more=link(controls,tr("更多", "More"),v->expand(!expanded));
        editKeys=link(controls,tr("编辑", "Edit"),v->{editing=!editing;if(editing)expanded=true;refresh();});
        grid=new LinearLayout(this);grid.setOrientation(LinearLayout.VERTICAL);page.addView(grid,-1,-2);
        LinearLayout tools=row();
        TextView heading=label(tools,tr("草稿", "Draft"),18,ink);heading.setTypeface(Typeface.DEFAULT_BOLD);
        link(tools,tr("清空", "Clear"),v->{if(draft.length()>0)new AlertDialog.Builder(this).setMessage(tr("清空当前草稿？", "Clear current draft?")).setPositiveButton(tr("清空", "Clear"),(d,w)->draft.setText("")).setNegativeButton(tr("取消", "Cancel"),null).show();});
        draft=new EditText(this);draft.setHint(tr("识别结果会保存在这里，也可手动输入", "Dictate or type here"));draft.setHintTextColor(muted);draft.setTextColor(ink);draft.setTextSize(16);
        draft.setContentDescription(tr("语音草稿", "Voice draft"));draft.setMinLines(4);draft.setMaxLines(5);draft.setBackground(shape(card));draft.setPadding(dp(15),dp(14),dp(15),dp(14));add(page,draft,-1);
        draft.setGravity(Gravity.TOP|Gravity.START);
        ((LinearLayout.LayoutParams)draft.getLayoutParams()).weight=1;
        draft.setText(state==null?"":state.getString("draft",""));
        LinearLayout bottom=row();button(bottom,tr("系统听写", "System dictation"),50,v->systemVoice());button(bottom,tr("输入法语音", "Keyboard voice"),50,v->imeVoice());
        Button insert=button(bottom,tr("填入光标", "Insert"),50,v->{String s=draft.getText().toString();if(!s.isEmpty())send("text",s,null);else toast(tr("草稿为空", "Empty draft"));});
        skin(insert,accent);insert.setTextColor(bg);
        LinearLayout feedback=row();
        status=label(feedback,hint(),14,muted);status.setMinHeight(dp(48));status.setGravity(Gravity.CENTER);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        mode=link(feedback,tr("取消录音", "Cancel recording"),v->cancelVoice());mode.setTextColor(warn);
        page.removeView(feedback);root.addView(feedback,-1,-2);
        status.setMaxLines(2);status.setEllipsize(android.text.TextUtils.TruncateAt.END);
        dock=new LinearLayout(this);root.addView(dock,-1,-2);
        mic=button(dock,"",110,v->{if(!listening())begin();else stop();});
        mic.setTypeface(Typeface.DEFAULT_BOLD);mic.setTextSize(20);mic.setTextColor(Color.WHITE);
        mic.setCompoundDrawables(null,new Symbol("mic",Color.WHITE,dp(Math.min(204,getResources().getConfiguration().screenWidthDp-172)),dp(29)),null,null);
        mic.setCompoundDrawablePadding(dp(12));mic.setPadding(0,dp(15),0,dp(14));
        mic.setOnTouchListener((v,e)->{
            if(!hold)return false;
            switch(e.getActionMasked()){
                case MotionEvent.ACTION_DOWN:v.getParent().requestDisallowInterceptTouchEvent(true);begin();break;
                case MotionEvent.ACTION_UP:stop();break;
                case MotionEvent.ACTION_CANCEL:cancelVoice();break;
            }
            return true;
        });
        enter=button(dock,tr("发送", "Send"),110,v->send("key","Enter",null));
        fit(enter,88);enter.setTextSize(17);enter.setTextColor(accent);
        enter.setCompoundDrawables(null,icon("send",accent,26),null,null);
        enter.setCompoundDrawablePadding(dp(10));enter.setPadding(0,dp(19),0,dp(17));
        enter.setContentDescription(tr("向电脑发送回车键", "Send Enter to computer"));
        skin(enter,night?0xff233456:0xffdfe8ff);
        layoutDock();
    }
    @Override protected void onSaveInstanceState(Bundle state){
        state.putString("draft",draft.getText().toString());super.onSaveInstanceState(state);
    }
    void idle(){
        GradientDrawable g=new GradientDrawable(GradientDrawable.Orientation.TL_BR,new int[]{0xff3567e9,0xff4645cc});
        g.setCornerRadius(dp(22));
        mic.setBackground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x44ffffff),g,null));
        mic.setText(autoSend?tr("按住说话 · 松开发送", "Hold to talk · Release to send"):hold?tr("按住说话", "Hold to talk"):tr("点击说话", "Tap to talk"));mode.setVisibility(View.GONE);options.setEnabled(true);options.setAlpha(1);
    }
    static int phraseLength(String a){return a.startsWith("文本:")?3:a.startsWith("text:")?5:0;}
    String read(int i,int j){return readFor(group,i,j);}
    String readFor(String owner,int i,int j){return pref.getString(owner+"#"+i+"#"+j,i<defaults.length?defaults[i][j]:"");}
    String displayKey(String action){
        if(!windows||phraseLength(action)>0)return action;
        if(action.equalsIgnoreCase("Cmd+Tab"))return "Alt+Tab";
        return action.replaceAll("(?i)cmd[+]","Ctrl+").replaceAll("(?i)option[+]","Alt+");
    }
    // Keep legacy indices and preference keys stable when hiding or adding keys.
    final int[] originalOrder={0,1,5,3,4,2,6,7,8};
    String prefix(int i){return group+"#"+i+"#";}
    List<Integer> customIds(){
        List<Integer> ids=new ArrayList<>();
        for(String id:pref.getStringSet(group+"#extra",Collections.emptySet()))ids.add(Integer.parseInt(id));
        Collections.sort(ids);
        return ids;
    }
    boolean hidden(int i){return pref.getBoolean(prefix(i)+"hidden",false);}
    void refresh(){
        if(!editing)group=automatic?app:"";
        profile.setText(editing?tr("编辑按键", "Edit key"):group.isEmpty()?tr("快捷键", "Shortcuts"):group+tr(" 快捷键", " shortcuts"));
        editKeys.setText(editing?tr("完成", "Done"):tr("编辑", "Edit"));editKeys.setCompoundDrawablePadding(dp(5));
        editKeys.setCompoundDrawables(editing?null:icon("edit",accent,17),null,null,null);
        grid.removeAllViews();
        List<Integer> order=new ArrayList<>();
        for(int index:originalOrder)order.add(index);
        order.addAll(customIds());
        LinearLayout line=null;
        int visible=0;
        for(int i:order){
            String action=read(i,1),name=read(i,0);
            boolean custom=i>=defaults.length||!action.equals(defaults[i][1]);
            boolean send=action.equalsIgnoreCase("Enter");
            if(!editing&&(hidden(i)||autoSend&&send))continue;
            if(visible++>=3&&!editing&&!expanded)continue;
            if((visible-1)%3==0){
                line=new LinearLayout(this);
                grid.addView(line,-1,-2);
            }
            Button b=button(line,"",88,v->{if(editing)edit(i);else fire(i);});
            b.setOnLongClickListener(v->{edit(i);return true;});
            b.setCompoundDrawablePadding(dp(4));b.setPadding(dp(4),dp(10),dp(4),dp(10));
            int color=hidden(i)?muted:send?accent:ink;
            b.setCompoundDrawables(null,icon(editing?"edit":custom?"key":icons[i],editing?accent:color,21),null,null);
            String summary=hidden(i)?tr("已隐藏","Hidden"):phraseLength(action)>0?tr("常用语", "Phrase"):windows?displayKey(action):action.replace("Cmd+","⌘ ").replace("Shift+","⇧ ").replace("Ctrl+","⌃ ").replace("Alt+","⌥ ");
            android.text.SpannableString title=new android.text.SpannableString(name+"\n"+summary);
            title.setSpan(new android.text.style.ForegroundColorSpan(muted),name.length()+1,title.length(),33);
            title.setSpan(new android.text.style.RelativeSizeSpan(.82f),name.length()+1,title.length(),33);
            b.setText(title);b.setTextColor(color);
            skin(b,send?(night?0xff233456:0xffdfe8ff):card);
        }
        more.setVisibility(visible>3&&!editing?View.VISIBLE:View.GONE);
        more.setText(expanded?tr("收起","Less"):tr("更多","More"));
        if(visible==0){
            TextView empty=new TextView(this);empty.setText(tr("暂无快捷键，点「编辑」添加。","No shortcuts. Tap Edit to add one."));
            empty.setTextColor(muted);empty.setPadding(dp(8),dp(12),dp(8),dp(12));grid.addView(empty);
        }
        if(editing){
            LinearLayout addRow=new LinearLayout(this);grid.addView(addRow);
            button(addRow,tr("添加快捷键","Add shortcut"),48,v->edit(-1)).setTextColor(accent);
        }
    }
    void edit(int index){
        boolean creating=index<0;
        int i=creating?pref.getInt(group+"#next",defaults.length):index;
        String p=prefix(i),owner=group;
        String original=read(i,1);
        ScrollView scroll=new ScrollView(this);
        LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);form.setPadding(dp(18),0,dp(18),0);scroll.addView(form);
        EditText name=new EditText(this),action=new EditText(this);
        name.setHint(tr("按键名称","Key name"));action.setHint(tr("动作","Action"));
        name.setText(read(i,0));action.setText(displayKey(original));form.addView(name);form.addView(action);
        CheckBox hide=toggle(form,tr("隐藏按键","Hide key"),hidden(i));
        if(creating)hide.setVisibility(View.GONE);
        AlertDialog.Builder builder=new AlertDialog.Builder(this)
            .setTitle(creating?tr("添加快捷键","Add shortcut"):tr("按键名称和动作", "Key name and action"))
            .setMessage(tr("例如 Cmd+Shift+P、Enter、Esc、Left、Alt+Tab，或输入「文本:继续执行」", "Try Cmd+Shift+P, Enter, Esc, Left, Alt+Tab or text:Continue").replace("Cmd+",windows?"Ctrl+":"Cmd+"))
            .setView(scroll).setPositiveButton(tr("保存","Save"),null).setNegativeButton(tr("取消","Cancel"),null);
        if(!creating&&i<defaults.length)builder.setNeutralButton(tr("恢复默认","Reset"),(d,w)->{
            pref.edit().remove(p+0).remove(p+1).remove(p+"hidden").apply();refresh();
        });
        if(!creating&&i>=defaults.length)builder.setNeutralButton(tr("移除","Remove"),(d,w)->{
            new AlertDialog.Builder(this).setMessage(tr("移除此快捷键？","Remove shortcut?"))
                .setNegativeButton(tr("取消","Cancel"),null).setPositiveButton(tr("移除","Remove"),(dialog,which)->{
                    Set<String> ids=new HashSet<>(pref.getStringSet(owner+"#extra",Collections.emptySet()));
                    ids.remove(String.valueOf(i));
                    pref.edit().putStringSet(owner+"#extra",ids).remove(p+0).remove(p+1).remove(p+"hidden").apply();refresh();
                }).show();
        });
        AlertDialog dialog=builder.show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String n=name.getText().toString().trim(),a=action.getText().toString().trim();
            if(n.isEmpty()||!(a.matches("(?i)((cmd|ctrl|alt|option|shift)\\+)*([a-z0-9=-]|enter|tab|esc|space|delete|left|right|up|down|f7)")||(phraseLength(a)>0&&a.length()>phraseLength(a)))){
                (n.isEmpty()?name:action).setError(tr("名称或按键格式无效", "Invalid name or shortcut"));return;
            }
            SharedPreferences.Editor change=pref.edit();
            if(creating){
                Set<String> ids=new HashSet<>(pref.getStringSet(owner+"#extra",Collections.emptySet()));
                ids.add(String.valueOf(i));change.putStringSet(owner+"#extra",ids).putInt(owner+"#next",i+1);
            }
            if(!n.equals(readFor(owner,i,0)))change.putString(p+0,n);
            if(!a.equals(displayKey(original)))change.putString(p+1,a);
            change.putBoolean(p+"hidden",hide.isChecked()).apply();
            dialog.dismiss();expanded=true;refresh();
        });
    }
    void fire(int i){
        String a=read(i,1);
        if(phraseLength(a)>0){send("text",a.substring(phraseLength(a)),null);return;}
        if(!displayKey(a).equalsIgnoreCase("Ctrl+C")){send("key",a,null);return;}
        if(!connected||app.isEmpty()){note(tr("请先连接电脑","Connect a computer first"));return;}
        String target=app;
        new AlertDialog.Builder(this).setMessage(tr("Ctrl+C 可能中断任务或退出终端会话。即将发送至 ","Ctrl+C can interrupt a task or exit a terminal session. Send it to ")+target+"?")
            .setNegativeButton(tr("取消","Cancel"),null).setPositiveButton(tr("发送","Send"),(d,w)->{
                if(connected&&target.equals(app))send("key","Ctrl+C",null);
                else note(tr("请先连接电脑","Connect a computer first"));
            }).show();
    }
    void request(String op,String value,String id,Consumer<JSONObject> done){
        String p=pair;
        String expected=(automatic || (op.equals("key") && (value.equals("Ctrl+C")||value.equals("F7")))) && (op.equals("key") || op.equals("text")) && !app.isEmpty()?app:null;
        worker.execute(()->{
            JSONObject reply=null;
            Link client=null;
            String failure=tr("配对信息无效，请重新扫码", "Invalid pairing. Scan again.");
            try{
                JSONObject json=new JSONObject().put("op",op).put("value",value).put("token",id).put("target",expected).put("lang",Language.code);
                if(op.equals("audio")){
                    json.put("speechLang",speechLanguage());
                    Vocabulary terms=vocabulary();
                    if(terms.valid()&&!terms.prompt.isEmpty())json.put("vocabulary",terms.prompt);
                }
                client=new Link(p);client.audio=op.equals("audio");
                javax.net.SocketFactory wifi=null;
                java.net.NetworkInterface iface=null;
                if(!client.host.startsWith("127.")){
                    android.net.ConnectivityManager cm=getSystemService(android.net.ConnectivityManager.class);
                    android.net.Network network=cm.getActiveNetwork();
                    android.net.NetworkCapabilities caps=cm.getNetworkCapabilities(network);
                    if(caps!=null && caps.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI)
                         && !caps.hasTransport(android.net.NetworkCapabilities.TRANSPORT_VPN)){
                        android.net.LinkProperties props=cm.getLinkProperties(network);
                        if(props!=null && props.getInterfaceName()!=null){
                            iface=java.net.NetworkInterface.getByName(props.getInterfaceName());
                            wifi=network.getSocketFactory();
                        }
                    }
                }
                reply=new JSONObject(client.send(json.toString(),39681,wifi,iface));
            }catch(Exception error){if(client!=null)failure=client.diagnosis(error);}
            String problem=failure,via=client==null?"":client.transport;
            JSONObject r=reply;
            ui.post(()->{
                if(!p.equals(pair)||isDestroyed())return;
                if(op.equals("status"))receiverStatus(r);
                if(r!=null&&r.has("app")){app=r.optString("app");connection(true,tr("已连接 · ", "Connected · ")+via+" · "+app);if(!editing&&!group.equals(automatic?app:""))refresh();}
                else if(r==null||op.equals("status"))connection(false,r==null?problem:r.optString("error"));
                done.accept(r);
            });
        });
    }
    void send(String op,String s,String id){
        if(pair.isEmpty()){pairMenu();return;}
        if(waiting||listening()||pendingVoice!=null){note(tr("请先结束录音或等待上次操作完成", "Finish recording or wait for the current action."));return;}
        waiting=true;note(tr("正在发送…", "Sending…"));
        request(op,s,id,r->{waiting=false;note(r==null?tr("未收到确认，请检查电脑后再重试", "No confirmation. Check computer before retrying."):r.has("error")?r.optString("error"):op.equals("submit")?tr("已填入并回车 · ", "Inserted and sent · ")+app:op.equals("text")?tr("已填入 ", "Inserted into ")+app:tr("已发送按键 · ", "Key sent · ")+displayKey(s));});
    }
    Runnable poll=new Runnable(){public void run(){
        if(!active)return;
        if(!polling&&!pair.isEmpty()&&!waiting&&!listening()){polling=true;request("status","",null,r->polling=false);}
        ui.postDelayed(this,3000);
    }};
    @Override protected void onResume(){super.onResume();active=true;ui.post(poll);}
    @Override protected void onPause(){if(waiting)token=null;active=false;ui.removeCallbacks(poll);cancelVoice();if(scanner!=null)scanner.dismiss();super.onPause();}
    @Override protected void onDestroy(){worker.shutdownNow();super.onDestroy();}
    void cancelVoice(){focusSession++;awaitingFocus=false;token=null;if(pendingVoice!=null){pendingVoice=null;idle();note(tr("已取消自动发送", "Auto-send cancelled"));}if(listening()){finishSpeech();note(tr("录音已取消", "Recording cancelled"));}}
    void finishSpeech(){
        generation++;if(local!=null){local.cancel=true;local=null;}
        SpeechRecognizer old=speech;speech=null;if(old!=null)old.destroy();idle();
    }
    void stop(){
        released=true;
        if(pendingVoice!=null){String text=pendingVoice;pendingVoice=null;idle();recognized(text);return;}
        if(listening()&&!stopRequested){stopRequested=true;mic.setText(tr("识别中…", "Recognizing…"));if(local!=null)local.stop=true;else if(ready)speech.stopListening();}}
    void imeVoice(){
        if(listening())cancelVoice();
        note(tr("点输入法的麦克风，说完后点「填入光标」", "Use the keyboard microphone, then tap Insert."));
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
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE,speechTag())
                .putExtra(RecognizerIntent.EXTRA_PROMPT,tr("说完后文字会放入草稿", "Your words will appear in drafts"));
            startActivityForResult(intent,37);
        }catch(ActivityNotFoundException|SecurityException unavailable){
            toast(tr("没有可用的系统听写，请使用输入法的麦克风", "No system dictation. Use the keyboard microphone."));imeVoice();
        }
    }
    @Override protected void onActivityResult(int code,int result,Intent data){
        super.onActivityResult(code,result,data);
        if(code!=37)return;
        ArrayList<String> a=data==null?null:data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
        if(result!=RESULT_OK||a==null||a.isEmpty()){note(tr("听写未返回文字，可改用「输入法语音」", "No transcript. Try keyboard dictation."));return;}
        draft.setText(a.get(0));note(tr("已存入草稿，确认后点「填入光标」", "Draft saved. Review and tap Insert."));
    }
    String speechError(int e){
        switch(e){
            case 1:case 2:return tr("语音服务联网失败，可改用输入法语音", "Network error. Try keyboard dictation.");
            case 3:return tr("麦克风录音失败，检查是否被占用", "Recording failed. Check microphone availability.");
            case 4:case 11:return tr("系统语音服务不可用，请切换输入法语音", "Speech unavailable. Try keyboard dictation.");
            case 5:return tr("语音服务启动或停止失败，请试系统听写", "Speech error. Try system dictation.");
            case 6:case 7:return tr("没听清，请等麦克风就绪后再说话", "Wait until the microphone is ready.");
            case 8:return tr("识别服务正忙，请稍后重试", "Speech service busy. Try later.");
            case 9:return tr("请在应用权限中允许麦克风", "Allow microphone access in settings");
            case 10:return tr("请求过多，请稍后再试", "Too many requests. Try later.");
            case 12:case 13:return tr("不支持所选语言或缺少语音包，请试系统听写", "Language pack missing. Try system dictation.");
            default:return tr("识别服务异常，请试输入法语音", "Speech error. Try keyboard dictation.");
        }
    }
    void begin(){
        if(waiting||listening()||pendingVoice!=null)return;
        if(engine==2&&(!connected||!whisperReady)){note(whisperStatus());return;}
        if(checkSelfPermission(RECORD_AUDIO)!=0){requestPermissions(new String[]{RECORD_AUDIO},1);return;}
        if(autoSend&&connected&&!supportsSubmit){note(tr("此接收端不支持自动发送，请切换为手动发送", "Auto-send unavailable. Switch to manual send."));return;}
        released=false;pendingVoice=null;
        boolean offline=engine!=1;
        if(!offline&&!SpeechRecognizer.isRecognitionAvailable(this)){note(tr("系统没有语音服务，请点「输入法语音」", "No speech service. Use keyboard dictation."));return;}
        int g=++generation;token=null;ready=false;stopRequested=false;
        mic.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS);
        skin(mic,live);mode.setVisibility(View.VISIBLE);options.setEnabled(false);options.setAlpha(.45f);mic.setText(tr("准备中…", "Preparing…"));note(tr("等待麦克风就绪", "Waiting for microphone"));
        // Recognition may finish before the receiver replies. Keep the target request
        // alive independently of the recognizer's lifecycle until cancel or delivery.
        int session=++focusSession;
        awaitingFocus=!pair.isEmpty();
        focusError=tr("尚未配对，文字已存入草稿", "Not paired. Draft saved.");
        if(awaitingFocus)request("begin","",null,r->{
            if(session!=focusSession||!active)return;
            awaitingFocus=false;
            token=r==null?null:r.optString("token",null);
            focusError=r==null?tr("电脑未确认输入框，已保留草稿", "Target unconfirmed. Draft saved."):r.optString("error",tr("未取得输入框，已保留草稿", "No input target. Draft saved."));
            if(pendingVoice!=null){
                String text=pendingVoice;pendingVoice=null;idle();
                if(!draft.getText().toString().equals(text)){note(tr("草稿已修改，请手动填入", "Draft changed. Insert manually."));return;}
                recognized(text);
            }
        });
        if(offline){
            note(engine==2?tr("准备录音…", "Preparing to record…"):tr("正在加载离线模型，请稍候", "Loading offline model. Please wait."));
            local=new Offline();
            local.start(getApplicationContext(),engine==2,
                ()->ui.post(()->{if(g==generation&&!stopRequested){mic.setText(autoSend?tr("松开发送", "Release to send"):hold?tr("松开结束", "Release to stop"):tr("点击结束", "Tap to stop"));note(engine==2?tr("正在录音 · 电脑转写", "Recording · Desktop transcription"):tr("离线识别中", "Listening offline"));}}),
                text->ui.post(()->{if(g==generation){finishSpeech();if(engine==2)transcribe(text);else recognized(text);}}),
                error->ui.post(()->{if(g==generation){finishSpeech();note(error);}}));
            return;
        }
        try {
        speech=SpeechRecognizer.createSpeechRecognizer(this);
        speech.setRecognitionListener(new RecognitionListener(){
            public void onReadyForSpeech(Bundle b){if(g!=generation)return;ready=true;if(stopRequested)speech.stopListening();else{mic.setText(autoSend?tr("松开发送", "Release to send"):hold?tr("松开结束", "Release to stop"):tr("点击结束", "Tap to stop"));note(hint());}}
            public void onBeginningOfSpeech(){}
            public void onRmsChanged(float f){}
            public void onBufferReceived(byte[] a){}
            public void onEndOfSpeech(){if(g==generation){stopRequested=true;mic.setText(tr("识别中…", "Recognizing…"));}}
            public void onError(int e){if(g==generation){finishSpeech();note(speechError(e)+" ("+e+")");}}
            public void onResults(Bundle b){
                if(g!=generation)return;
                ArrayList<String> a=b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                finishSpeech();
                if(a==null||a.isEmpty()){note(tr("未识别到文字", "No text recognized"));return;}
                recognized(a.get(0));
            }
            public void onPartialResults(Bundle b){if(g!=generation)return;ArrayList<String>a=b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);if(a!=null&&!a.isEmpty())note(a.get(0));}
            public void onEvent(int t,Bundle b){}
        });
        Intent i=new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE,speechTag()).putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS,true);
        speech.startListening(i);
        } catch(RuntimeException e) {finishSpeech();note(tr("无法启动识别，请试输入法语音", "Cannot start. Try keyboard dictation."));return;}
        ui.postDelayed(()->{if(g==generation){finishSpeech();note(tr("识别超时，请重试", "Recognition timed out. Try again."));}},120000);
    }
    void transcribe(String pcm){
        waiting=true;note(tr("电脑正在转写，首次加载可能需要几分钟", "Transcribing on your computer. First load may take minutes."));
        request("audio",pcm,null,r->{
            waiting=false;
            if(r==null||!r.has("text")){note(r==null?tr("未收到转写结果", "No transcript received"):r.optString("error",tr("转写失败", "Transcription failed")));return;}
            recognized(r.optString("text"));
        });
    }
    void recognized(String text){
        if(text.trim().isEmpty()){note(tr("没有识别到文字", "No speech recognized"));return;}
        draft.setText(text);
        if(!active){note(tr("已保留草稿", "Draft saved"));return;}
        if(awaitingFocus){pendingVoice=text;mode.setVisibility(View.VISIBLE);note(tr("正在等待电脑确认输入框…", "Waiting for input target…"));return;}
        if(token==null){note(focusError);return;}
        if(autoSend&&!released){pendingVoice=text;mode.setVisibility(View.VISIBLE);note(tr("松开后发送", "Send on release"));return;}
        String target=token;token=null;send(autoSend?"submit":"text",text,target);
    }
    void pairMenu(){
        if(waiting||listening()||pendingVoice!=null)return;
        new AlertDialog.Builder(this).setTitle(tr("连接电脑", "Connect computer")).setItems(new String[]{tr("扫码配对", "Scan QR code"),tr("手动输入配对串", "Enter pairing code"),tr("断开并忘记", "Disconnect and forget")},(d,w)->{
            if(w==0){if(checkSelfPermission(CAMERA)!=0)requestPermissions(new String[]{CAMERA},2);else scan();}
            else if(w==1){EditText e=new EditText(this);e.setHint(tr("粘贴电脑显示的配对串", "Paste pairing code from computer"));e.setInputType(129);
                new AlertDialog.Builder(this).setTitle(tr("手动配对", "Pair manually")).setView(e).setPositiveButton(tr("连接", "Connect"),(a,b)->connect(e.getText().toString().trim())).setNegativeButton(tr("取消", "Cancel"),null).show();}
            else connect("");
        }).show();
    }
    void connect(String value){
        try{if(!value.isEmpty())new Link(value);}catch(Exception e){toast(tr("配对串无效", "Invalid pairing code"));return;}
        if(!pair.equals(value))resetDesktopOptions();
        whisperReady=false;windowsWhisper=false;supportsSubmit=false;
        pair=value;app="";polling=false;saveReceiver();
        connection(false,value.isEmpty()?tr("已断开", "Disconnected"):tr("正在连接…", "Connecting…"));ui.removeCallbacks(poll);ui.post(poll);
    }
    @Override public void onRequestPermissionsResult(int code,String[] p,int[] r){
        if(r.length==0||r[0]!=0){toast(tr("权限未开启", "Permission denied"));return;}
        if(code==2)scan();else toast(tr("已授权，请再次开始说话", "Access granted. Start speaking again."));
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
                }catch(Exception e){scanner.dismiss();toast(tr("相机不可用，请手动配对", "Camera unavailable. Pair manually."));}
            }
        });
        scanner.show();scanner.getWindow().setLayout(-1,-1);
    }
    void release(){if(camera!=null){camera.stopPreview();camera.release();camera=null;}}
}
