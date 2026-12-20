// Attachment policy. Metadata only, no file contents or paths are stored.
static BOOL attachmentNodeKnown(id node, int depth, int *remaining, BOOL *found){
 if(!node||depth<0||--*remaining<0)return NO;
 NSString *role=get(node,@"AXRole");
 if([role isEqual:@"AXProgressIndicator"])return NO;
 NSString *labels=[[NSString stringWithFormat:@"%@ %@ %@ %@ %@",get(node,@"AXTitle")?:@"",get(node,@"AXDescription")?:@"",get(node,@"AXHelp")?:@"",get(node,@"AXIdentifier")?:@"",get(node,@"AXDOMClassList")?:@""] lowercaseString];
 for(NSString *token in @[@"uploading",@"正在上传",@"上传中"])if([labels containsString:token])return NO;
 if([@[@"AXImage",@"AXAttachment",@"AXFile"] containsObject:role]){
  *found=YES;
 }
 for(id child in get(node,@"AXChildren"))if(!attachmentNodeKnown(child,depth-1,remaining,found))return NO;
 return YES;
}
// Like 1.6, a draft that has attachments is still sent. The only thing that blocks
// sending is an upload that is visibly still in progress. If the composer area
// cannot be read, sending is allowed instead of being cancelled.
static BOOL attachmentClear(id field,NSString *key){
 if([key isEqual:WX])return NO;
 // Gemini's and Muse's composers share a container with the whole conversation, so scanning it
 // would read chat text. Sending is allowed, same as 1.6.
 if([key isEqual:Gemini]||[key isEqual:@"com.meta.endo"])return YES;
 id root=browser(key)?webRoot(field,YES):parent(field,composerLevels(key));
 if(!root||[get(root,@"AXRole")isEqual:@"AXWindow"])return YES;
 BOOL found=NO;int remaining=200;
 return attachmentNodeKnown(root,9,&remaining,&found);
}
