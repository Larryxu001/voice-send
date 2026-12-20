#define TESTING
#import "../src/VoiceSend.m"
#define verify(x) do{if(!(x)){NSLog(@"FAIL %d",__LINE__);return 1;}checks++;}while(0)
int main(){@autoreleasepool{
 int checks=0;
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.voicesend.test"];configure();
 for(NSString *k in @[GPT,Claude,Lark,Gemini,@"com.meta.endo",@"com.google.Chrome"])verify(allowed(k));verify(!allowed(WX));
 verify(!allowed(@"com.apple.Terminal"));verify(!allowed(@"com.apple.mail"));
 [prefs setBool:NO forKey:@"enabled"];verify(!allowed(GPT));
 [prefs setBool:YES forKey:@"enabled"];
 [prefs setBool:NO forKey:@"allow.com.openai.codex"];verify(!allowed(GPT));
 [prefs removePersistentDomainForName:@"local.voicesend.test"];
 NSDictionary *b=@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":@"发送"};
 NSDictionary *steer=@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":@"引导"};
 verify(matchesButton(steer,GPT));verify(!matchesButton(steer,Claude));verify(!matchesButton(steer,WX));
 NSMutableDictionary *e=[@{@"AXRole":@"AXTextArea",@"AXDOMClassList":@[@"ProseMirror"],@"AXDescription":@"使用 ChatGPT 工作",@"AXValue":@"\n"} mutableCopy];
 verify(editor(e,GPT));verify(!editor(e,Claude));verify([value(e)isEqual:@""]);
 e[@"AXValue"]=@"草稿";verify(value(e).length==2);
 e[@"AXParent"]=@{@"AXChildren":@[b]};verify(sendButton(e,GPT)==b);
 e[@"AXParent"]=@{@"AXChildren":@[b,b]};verify(!sendButton(e,GPT));
 verify(!matchesButton((@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":@"停止"}),GPT));
 verify(!matchesButton((@{@"AXRole":@"AXButton",@"AXEnabled":@NO,@"AXDescription":@"发送"}),GPT));
 e[@"AXDescription"]=@"Prompt";verify(editor(e,Claude));
 verify(matchesButton((@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":@"Send message"}),Claude));
 e[@"AXDOMClassList"]=@[@"editor-kit-container"];
 verify(!editor(e,Lark));
 e[@"AXParent"]=@{@"AXParent":@{@"AXDOMClassList":@[@"lark__editor--chat"]}};
 verify(editor(e,Lark));verify(matchesButton((@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDOMClassList":@[@"send-button-container"]}),Lark));
 verify(!ready(2,@"你好",0));heard=YES;verify(!ready(3,@"你好",1));verify(!ready(4,@"你好",0));verify(!ready(4.6,@"你好",0));
 verify(!ready(4.8,@"你好啊",0));verify(ready(5.7,@"你好啊",0));verify(!ready(7,@"",0));verify(!ready(8,@"",0));
 int width=900,height=700;
 unsigned char *p=malloc(width*height);memset(p,230,width*height);
 verify(!layout(p,width,height).x);
 for(int y=0;y<height;y++){p[y*width+62]=160;p[y*width+290]=199;}
 for(int x=300;x<width-12;x++){p[52*width+x]=202;p[540*width+x]=202;}
 verify(!layout(p,width,height).x);
 for(int y=18;y<30;y++)memset(p+y*width+320,30,18);
 Layout base=layout(p,width,height);
 verify(base.x==289&&base.y==541&&base.ink==0);
 for(int y=600;y<615;y++)memset(p+y*width+315,40,40);
 Layout typed=layout(p,width,height);
 verify(compatible(base,typed)&&typed.ink>55);
 memset(p+21*width+330,230,5);
 verify(!compatible(base,layout(p,width,height)));
 verify(!layout(p,400,300).x);
 NSDictionary *disabled=@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDOMClassList":@[@"send-button-container",@"send-button-container--disable"]};
 NSDictionary *enabled=@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDOMClassList":@[@"send-button-container"]};
 NSDictionary *container=@{@"AXDOMClassList":@[@"lark__editor--chat"],@"AXChildren":@[disabled]};
 e[@"AXParent"]=@{@"AXParent":container};
 e[@"AXValue"]=@"发送给 测试联系人\n\u200b\n\u200b";
 verify(editor(e,Lark));verify(value(e).length==0);verify(!sendButton(e,Lark));
 e[@"AXValue"]=@"草稿";verify(value(e).length==2);
 e[@"AXParent"]=@{@"AXParent":@{@"AXDOMClassList":@[@"lark__editor--chat"],@"AXChildren":@[enabled]}};
 e[@"AXValue"]=@"发送给 同事";verify(value(e).length>0);verify(sendButton(e,Lark)==enabled);
 NSDictionary *submit=@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":@"提交",@"AXIdentifier":@"send_button"};
 e[@"AXParent"]=@{@"AXParent":@{@"AXRole":@"AXScrollArea",@"AXChildren":@[submit]}};
 e[@"AXDescription"]=@"问问 Gemini";
 verify(editor(e,Gemini));verify(sendButton(e,Gemini)==submit);verify(!matchesButton(submit,GPT));
 verify(!matchesButton((@{@"AXRole":@"AXButton",@"AXEnabled":@YES,@"AXDescription":@"提交"}),Gemini));
 memset(p+542*width,230,width*(height-542));
 for(int j=height-46;j<height-31;j++)memset(p+j*width+315,20,44);
 verify(layout(p,width,height).ink==0);
 for(int j=553;j<570;j++)memset(p+j*width+310,30,2);
 Layout cursor=layout(p,width,height);
 verify(cursor.caret&&cursor.ink==0);
 for(int j=553;j<570;j++)memset(p+j*width+315,30,14);
 Layout firstLine=layout(p,width,height);
 verify(!firstLine.caret&&firstLine.ink>55);
 free(p);
 [NSApplication sharedApplication];stop(@"测试");
 Controller *h=[Controller new];verify([h respondsToSelector:@selector(showSettings:)]);
 NSLog(@"PASS %d",checks);
}}
