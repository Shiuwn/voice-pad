package pad.voice;

import java.io.*;
import java.util.*;

final class Language {
    static final List<String> codes=Arrays.asList("", "zh", "en", "ja", "ko", "es", "pt", "fr", "de", "ru");
    static String[] names(){
        return new String[]{tr("跟随系统","System default"),"简体中文","English","日本語","한국어","Español","Português","Français","Deutsch","Русский"};
    }
    static volatile String code=Locale.getDefault().getLanguage();
    private static volatile Map<String,String> translations=Collections.emptyMap();

    static void load(String locale, InputStream input)throws IOException{
        int column=codes.indexOf(locale)-2;
        Map<String,String> table=new HashMap<>();
        try(BufferedReader reader=new BufferedReader(new InputStreamReader(input,"UTF-8"))){
            if(column>0){
                String line;
                while((line=reader.readLine())!=null){
                    String[] entry=line.split("\t",-1);
                    if(entry.length!=codes.size()-2)throw new IOException("Invalid translation row");
                    table.put(entry[0],entry[column]);
                }
            }
        }
        translations=table;
        code=codes.indexOf(locale)>0?locale:"en";
    }
    static boolean chinese(){return "zh".equals(code);}
    static String tr(String zh,String en){
        if(chinese())return zh;
        // Some messages are prefixes, followed by a device name or a byte count.
        if(en.endsWith(" ")){
            String prefix=en.substring(0,en.length()-1);
            return translations.getOrDefault(prefix,prefix)+" ";
        }
        return translations.getOrDefault(en,en);
    }
}
