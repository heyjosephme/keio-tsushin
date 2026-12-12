import { Controller } from "@hotwired/stimulus"

// Submits a field's form as soon as its value changes:
//   f.select(..., data: { controller: "auto-submit", action: "auto-submit#submit" })
// (An inline onchange="this.form.submit()" would be blocked by the content security policy.)
export default class extends Controller {
  submit() {
    this.element.form.submit()
  }
}
