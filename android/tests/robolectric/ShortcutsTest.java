package pad.voice;

import android.app.AlertDialog;
import android.view.*;
import android.widget.*;
import org.junit.*;
import org.junit.runner.RunWith;
import org.robolectric.*;
import org.robolectric.annotation.Config;
import org.robolectric.shadows.ShadowDialog;
import static org.junit.Assert.*;

@RunWith(RobolectricTestRunner.class)
@Config(sdk=35,qualifiers="en-w412dp-h902dp-xhdpi")
public class ShortcutsTest {
    private View findForm(View view){
        if(view instanceof ScrollView)return ((ScrollView)view).getChildAt(0);
        if(view instanceof ViewGroup){
            ViewGroup group=(ViewGroup)view;
            for(int i=0;i<group.getChildCount();i++){
                View found=findForm(group.getChildAt(i));
                if(found!=null)return found;
            }
        }
        return null;
    }

    @Test public void preserveOldSlotsAddHideAndConfirm(){
        Main m=Robolectric.buildActivity(Main.class).setup().get();
        m.pref.edit().putString("#5#0","My paste").putString("#5#1","F7").apply();
        m.refresh();
        assertEquals(1,m.grid.getChildCount());
        assertEquals("My paste",m.read(5,0));
        assertEquals("F7",m.read(5,1));
        assertTrue(m.customIds().isEmpty());
        m.editKeys.performClick();
        m.edit(-1);
        AlertDialog dialog=(AlertDialog)ShadowDialog.getLatestDialog();
        LinearLayout form=(LinearLayout)findForm(dialog.findViewById(android.R.id.custom));
        ((EditText)form.getChildAt(0)).setText("Stop");
        ((EditText)form.getChildAt(1)).setText("ctrl+c");
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).performClick();
        assertEquals("Stop",m.read(9,0));
        assertEquals("ctrl+c",m.read(9,1));
        assertEquals(1,m.customIds().size());
        m.editKeys.performClick();
        m.app="Cursor";m.connected=true;m.fire(9);
        AlertDialog confirm=(AlertDialog)ShadowDialog.getLatestDialog();
        assertTrue(confirm.isShowing());
        assertTrue(((TextView)confirm.findViewById(android.R.id.message)).getText().toString().contains("Ctrl+C"));
        confirm.dismiss();
        for(int i=0;i<10;i++)m.pref.edit().putBoolean(m.prefix(i)+"hidden",true).apply();
        m.refresh();
        assertTrue(m.grid.getChildAt(0) instanceof TextView);
        m.editKeys.performClick();
        assertEquals(5,m.grid.getChildCount());
        assertEquals("F7",m.read(5,1));
    }
}
