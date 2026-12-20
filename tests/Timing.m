#define TESTING
#define SIMULATION
#import "../src/VoiceSend.m"
int main(){@autoreleasepool{
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.voicesend.scenarios"]; configure();testApp=GPT;
 for(int i=0;i<14;i++){
  NSDictionary *button=@{@"AXRole":@"AXButton",@"AXEnabled":@(i!=4),@"AXDescription":@"发送"};
  NSMutableDictionary *f=[@{@"AXRole":@"AXTextArea",@"AXDOMClassList":@[@"ProseMirror"],@"AXDescription":@"使用 ChatGPT 工作",@"AXValue":(i==1||i==10||i==13)?@"已有草稿":@"\n",@"AXFocused":@YES,@"AXParent":@{@"AXRole":@"AXGroup",@"AXChildren":@[button]}} mutableCopy];
  fakeApp=@{@"AXFocusedWindow":@{@"AXTitle":@"模拟对话"},@"AXFocusedUIElement":f};
  clicks=0;interruption=NO;held=YES;recording=i>=9;clockTime=100;tick();
  clockTime+=.19;recording=i!=3&&i!=12;tick();
  f[@"AXValue"]=i==5?@"":i==13?@"已有草稿":@"测试";
  if(i!=2)clockTime+=1;
  held=NO;recording=i==6||i==11;interruption=i==7;tick();
  for(int j=0;j<160;j++){
   clockTime+=.05;
   if(i==8&&j==11)f[@"AXValue"]=@"修订后";
   tick();
   if(clicks&&(clockTime-up<(i==8?1.39:.79)))return 2;
  }
  printf("case=%d clicks=%d\n",i,clicks);
  // 1 and 10: text already in the box, then dictation adds more -> sent.
  // 13: text already in the box, nothing new dictated -> never sent.
  if(clicks!=(i==0||i==1||i==8||i==9||i==10))return 1;
 }
}}
