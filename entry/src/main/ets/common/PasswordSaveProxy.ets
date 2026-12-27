/**
 * 网页 -> ArkTS 的密码保存回调桥。
 * 通过 WebviewController.registerJavaScriptProxy 注册为 window.khPwdBridge，
 * 页面里的「保存密码」小按钮点击后调用 save()，由浏览器弹出确认框。
 */
export class PasswordSaveProxy {
  onSave: ((username: string, password: string, origin: string) => void) | null = null;
  // Edge 式非密码表单记忆：提交时上报字段，加载时读取已记住的值
  onFormSubmit: ((origin: string, fieldsJson: string) => void) | null = null;
  getForms: ((origin: string) => string) | null = null;

  save(username: string, password: string, origin: string): void {
    if (this.onSave !== null) {
      this.onSave(username, password, origin);
    }
  }

  formSubmit(origin: string, fieldsJson: string): void {
    if (this.onFormSubmit !== null) {
      this.onFormSubmit(origin, fieldsJson);
    }
  }

  formsFor(origin: string): string {
    return this.getForms !== null ? this.getForms(origin) : '[]';
  }
}
