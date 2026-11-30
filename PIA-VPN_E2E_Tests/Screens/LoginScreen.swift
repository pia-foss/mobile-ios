import PIAAccessibility
import XCTest

extension XCUIApplication {
    var loginButton: XCUIElement { button(with: A11y.Login.submit) }
    var loginUsernameTextField: XCUIElement { textField(with: A11y.Login.username) }
    var loginPasswordTextField: XCUIElement { secureTextField(with: A11y.Login.password) }
    var loginErrorMessage: XCUIElement { otherElement(with: A11y.Login.errorBanner) }

    func logIn(with credentials: Credentials) {
        loginUsernameTextField.waitForElementToAppear()
        loginPasswordTextField.waitForElementToAppear()
        loginUsernameTextField.tap()
        loginUsernameTextField.typeText(credentials.username)
        loginPasswordTextField.tap()
        loginPasswordTextField.typeText(credentials.password)
        loginButton.tap()
    }
}
