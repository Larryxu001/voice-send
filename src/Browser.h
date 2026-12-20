// Only the focused editor inside an HTTPS document can be used.
static NSDictionary *browserApps(void){
 return @{@"com.google.Chrome":@"Chrome",@"com.apple.Safari":@"Safari",@"org.mozilla.firefox":@"Firefox",@"com.microsoft.edgemac":@"Edge",@"com.brave.Browser":@"Brave",@"company.thebrowser.Browser":@"Arc"};
}
static BOOL browser(NSString *key){return key&&browserApps()[key]!=nil;}
static NSString *documentAddress(id field){
 id n=field;
 for(int i=0;n&&i<48;i++,n=get(n,@"AXParent")){
  if(![get(n,@"AXRole") isEqual:@"AXWebArea"])continue;
  id rawURL=get(n,@"AXURL");
  NSURL *url=[rawURL isKindOfClass:NSURL.class]?rawURL:[NSURL URLWithString:[rawURL description]?:@""];
  if(![url.scheme.lowercaseString isEqual:@"https"]||url.user||url.password||(url.port&&url.port.intValue!=443))return nil;
  if(![@[@"chatgpt.com",@"claude.ai",@"gemini.google.com",@"chat.deepseek.com"] containsObject:url.host.lowercaseString])return nil;
  return url.absoluteString;
 }
 return nil;
}
static BOOL webEditor(id e){
 if(![get(e,@"AXFocused") boolValue]||!documentAddress(e))return NO;
 if([get(e,@"AXDOMIdentifier") isEqual:@"prompt-textarea"]||cls(e,@"ProseMirror")||cls(e,@"ql-editor"))return YES;
 for(NSString *key in @[@"AXDescription",@"AXPlaceholderValue",@"AXHelp"]){
  NSString *label=[get(e,key) lowercaseString];
  for(NSString *prefix in @[@"ask anything",@"message chatgpt",@"message claude",@"ask gemini",@"message deepseek",@"询问任何问题",@"问问 gemini",@"给 claude",@"给 deepseek",@"向 deepseek",@"给 chatgpt"])
   if([label hasPrefix:prefix])return YES;
 }
 return NO;
}
static id webRoot(id e,BOOL requireButton){
 for(int i=0;i<8;i++){
  e=get(e,@"AXParent");
  NSString *role=get(e,@"AXRole");
  if(!e||!role||[role isEqual:@"AXWebArea"]||[role isEqual:@"AXWindow"])break;
  if([role isEqual:@"AXForm"]||[get(e,@"AXDOMIdentifier")isEqual:@"composer-background"]||
     cls(e,@"input-area-container")||cls(e,@"chat-input")||
     (requireButton&&unique(e,bid,YES,6)))return e;
 }
 return nil;
}
static NSString *initialURL;
