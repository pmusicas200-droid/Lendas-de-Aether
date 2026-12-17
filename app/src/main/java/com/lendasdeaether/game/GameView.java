package com.lendasdeaether.game;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.view.MotionEvent;
import android.view.View;

public class GameView extends View {
    private final Paint p = new Paint( Paint.ANTI_ALIAS_FLAG );
    private float heroX = 0.28f, heroY = 0.57f;
    private float slimeX = 0.68f, slimeY = 0.55f;
    private int hp = 100, potions = 3, xp = 0, level = 1;
    private boolean slimeAlive = true, crystalFound = false, won = false;
    private long lastAttack = 0;
    private String message = "Encontre o Cristal de Aether!";
    private long messageUntil = System.currentTimeMillis() + 5000;
    private boolean left, right, up, down;

    public GameView(Context context) { super(context); setFocusable(true); }

    private void paint(Canvas c, int color) { p.setColor(color); p.setStyle(Paint.Style.FILL); }
    private void text(Canvas c, String s, float x, float y, float size, int color) {
        paint(c, color); p.setTextSize(size); p.setTypeface(android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.BOLD)); c.drawText(s, x, y, p);
    }
    private void rect(Canvas c, float l, float t, float r, float b, int color, float radius) {
        paint(c, color); c.drawRoundRect(new RectF(l,t,r,b), radius, radius, p);
    }
    private float w, h;

    @Override protected void onDraw(Canvas c) {
        super.onDraw(c); w=getWidth(); h=getHeight();
        // Floresta e trilha
        paint(c, Color.rgb(28,83,53)); c.drawRect(0,0,w,h,p);
        paint(c, Color.rgb(48,111,64));
        for(int i=0;i<18;i++){ float x=(i*137f)%w, y=(i*83f)%h; c.drawCircle(x,y,22+(i%3)*5,p); }
        paint(c, Color.rgb(126,105,68)); c.drawOval(w*.12f,h*.30f,w*.88f,h*.82f,p);
        paint(c, Color.rgb(157,133,86)); c.drawOval(w*.17f,h*.35f,w*.83f,h*.77f,p);
        // árvores
        for(int i=0;i<10;i++){ float x=(i*193f+45)%w, y=(i*71f+35)%h; paint(c,Color.rgb(83,55,35)); c.drawRect(x-5,y,x+5,y+28,p); paint(c,Color.rgb(18,61,39)); c.drawCircle(x,y,24,p); }
        // crystal
        if (!crystalFound) {
            paint(c, Color.rgb(92,235,255));
            float cx=w*.84f, cy=h*.43f;
            PathHelper.diamond(c,p,cx,cy,17);
            text(c,"✦",cx-8,cy+7,22,Color.WHITE);
        }
        // slime
        if(slimeAlive){
            paint(c,Color.rgb(85,220,113)); c.drawOval(slimeX*w-24,slimeY*h-17,slimeX*w+24,slimeY*h+17,p);
            paint(c,Color.rgb(20,75,42)); c.drawCircle(slimeX*w-8,slimeY*h-3,3,p); c.drawCircle(slimeX*w+8,slimeY*h-3,3,p);
            rect(c,slimeX*w-24,slimeY*h-29,slimeX*w+24,slimeY*h-23,Color.DKGRAY,4);
            rect(c,slimeX*w-24,slimeY*h-29,slimeX*w+24,slimeY*h-23,Color.rgb(235,75,70),4);
        }
        // hero
        paint(c,Color.rgb(39,63,112)); c.drawCircle(heroX*w,heroY*h,15,p);
        paint(c,Color.rgb(232,184,139)); c.drawCircle(heroX*w,heroY*h-17,10,p);
        paint(c,Color.rgb(220,220,235)); c.drawRect(heroX*w-12,heroY*h+10,heroX*w+12,heroY*h+15,p);
        // HUD
        rect(c,14,12,250,82,0xCC10251B,12);
        text(c,"LENDAS DE AETHER",26,34,17,Color.WHITE);
        text(c,"Nv. "+level+"   XP: "+xp+"/30",26,56,14,Color.rgb(255,226,139));
        rect(c,26,64,226,74,Color.DKGRAY,5); rect(c,26,64,26+200*hp/100f,74,Color.rgb(220,65,65),5);
        text(c,"♥ "+hp+"/100",260,31,15,Color.WHITE);
        text(c,"Poções: "+potions,260,53,14,Color.WHITE);
        rect(c,w-300,12,w-14,61,0xCC10251B,10);
        text(c,crystalFound?"MISSÃO CONCLUÍDA!":"MISSÃO: encontre o Cristal",w-286,34,15,Color.WHITE);
        text(c,slimeAlive?"Derrote o slime e siga até o cristal":"O caminho está livre!",w-286,52,12,Color.rgb(255,226,139));
        if(System.currentTimeMillis()<messageUntil){
            rect(c,w*.31f,h*.12f,w*.69f,h*.21f,0xDD10251B,12);
            text(c,message,w*.33f,h*.18f,17,Color.WHITE);
        }
        // controles
        rect(c,25,h-83,178,h-20,0xAA17251D,18);
        text(c,"◀",42,h-43,26,Color.WHITE); text(c,"▲",91,h-65,24,Color.WHITE); text(c,"▼",96,h-25,24,Color.WHITE); text(c,"▶",143,h-43,26,Color.WHITE);
        rect(c,w-190,h-83,w-25,h-20,0xCC17251D,18);
        text(c,"ATACAR",w-175,h-43,16,Color.WHITE);
        text(c,"POÇÃO",w-95,h-43,15,Color.rgb(255,220,120));
        if(won){ rect(c,w*.30f,h*.30f,w*.70f,h*.68f,0xEE10251B,18); text(c,"LENDAS DE AETHER",w*.36f,h*.40f,24,Color.WHITE); text(c,"Você encontrou o Cristal!",w*.36f,h*.49f,18,Color.rgb(130,245,255)); text(c,"A primeira aventura terminou.",w*.36f,h*.56f,15,Color.WHITE); }
        // movimento contínuo
        float speed=.0035f;
        if(left)heroX-=speed; if(right)heroX+=speed; if(up)heroY-=speed; if(down)heroY+=speed;
        heroX=Math.max(.08f,Math.min(.92f,heroX)); heroY=Math.max(.18f,Math.min(.83f,heroY));
        if(slimeAlive && Math.abs(heroX-slimeX)<.035f && Math.abs(heroY-slimeY)<.04f && System.currentTimeMillis()%1100<24){ hp=Math.max(0,hp-3); if(hp==0){hp=50; message="Você recuperou forças!"; messageUntil=System.currentTimeMillis()+1800;} }
        if(!crystalFound && !slimeAlive && Math.abs(heroX-.84f)<.055f && Math.abs(heroY-.43f)<.09f){ crystalFound=true; won=true; message="Cristal de Aether encontrado!"; messageUntil=Long.MAX_VALUE; }
        postInvalidateDelayed(30);
    }

    private void attack(){
        long now=System.currentTimeMillis(); if(now-lastAttack<450)return; lastAttack=now;
        if(slimeAlive && Math.hypot(heroX-slimeX,heroY-slimeY)<.19){
            slimeAlive=false; xp+=30; if(xp>=30){level++;xp=0;} message="Slime derrotado! Vá ao cristal azul."; messageUntil=now+3500;
        } else { message="Chegue mais perto do slime para atacar."; messageUntil=now+1600; }
    }
    private void potion(){ if(potions>0 && hp<100){potions--;hp=Math.min(100,hp+35);message="Poção usada! +35 de vida.";messageUntil=System.currentTimeMillis()+1800;} else {message=potions==0?"Sem poções!":"Sua vida já está cheia.";messageUntil=System.currentTimeMillis()+1500;} }

    @Override public boolean onTouchEvent(MotionEvent e){
        float x=e.getX(), y=e.getY(); int action=e.getActionMasked();
        if(action==MotionEvent.ACTION_UP || action==MotionEvent.ACTION_CANCEL){left=right=up=down=false;return true;}
        if(action==MotionEvent.ACTION_DOWN || action==MotionEvent.ACTION_MOVE){
            left=right=up=down=false;
            if(y>h-100 && x<205){ if(x<82)left=true; else if(x<137) { if(y<h-52)up=true; else down=true; } else right=true; }
            else if(y>h-100 && x>w-195){ if(x>w-110)potion(); else attack(); }
            else if(action==MotionEvent.ACTION_DOWN && !won){ if(x>w*.72f && y<h*.65f && !slimeAlive){heroX=.84f;heroY=.43f;} }
            return true;
        }
        return true;
    }
}
class PathHelper {
    static void diamond(Canvas c, Paint p, float x, float y, float r) {
        p.setColor(Color.rgb(93,235,255));
        android.graphics.Path path=new android.graphics.Path();
        path.moveTo(x,y-r); path.lineTo(x+r*.65f,y); path.lineTo(x,y+r); path.lineTo(x-r*.65f,y); path.close();
        c.drawPath(path,p);
    }
}
