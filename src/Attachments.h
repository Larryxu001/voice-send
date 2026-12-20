// Attachment policy. Metadata only, no file contents or paths are stored.
static BOOL attachmentNodeKnown(id node, int depth, int *remaining, BOOL *found){
 // Running out of depth or budget without seeing any upload in progress is not a reason to block.
 if(!node||depth<0||--*remaining<0)return YES;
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
// An attachment that is ready (not uploading, not loading) is sent together with the
// text. The only thing that blocks sending is an upload or load that is visibly still
// in progress. If the composer area cannot be read, sending is allowed.
static BOOL attachmentClear(id field,NSString *key){
 if([key isEqual:WX])return NO;
 BOOL narrow=[key isEqual:Gemini]||[key isEqual:@"com.meta.endo"];
 if(narrow){
  // These composers share a container with the whole conversation, so only the
  // text box's own scroll area and the send button's container are inspected.
  BOOL found=NO;int remaining=200;
  id a=parent(field,1);
  if(a&&!attachmentNodeKnown(a,6,&remaining,&found))return NO;
  id b=sendButton(field,key);
  id c=b?parent(b,1):nil;
  if(c&&![c isEqual:a]&&!attachmentNodeKnown(c,6,&remaining,&found))return NO;
  return YES;
 }
 id root=browser(key)?webRoot(field,YES):parent(field,composerLevels(key));
 if(!root||[get(root,@"AXRole")isEqual:@"AXWindow"])return YES;
 BOOL found=NO;int remaining=200;
 return attachmentNodeKnown(root,9,&remaining,&found);
}
