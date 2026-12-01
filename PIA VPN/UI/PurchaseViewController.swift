//
//  PurchaseViewController.swift
//  PIALibrary-iOS
//
//  Created by Davide De Rosa on 10/19/17.
//  Copyright © 2020 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  The Private Internet Access iOS Client is free software: you can redistribute it and/or
//  modify it under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option) any later version.
//
//  The Private Internet Access iOS Client is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
//  or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
//  details.
//
//  You should have received a copy of the GNU General Public License along with the Private
//  Internet Access iOS Client.  If not, see <https://www.gnu.org/licenses/>.
//

import PIAAssetsMobile
import PIADesignSystem
import PIALibrary
import PIALocalizations
import PIAUIKit
import UIKit

private let log = PIALogger.logger(for: PurchaseViewController.self)

final class PurchaseViewController: AutolayoutViewController, BrandableNavigationBar {

    private struct Cells {
        static let plan = "PlanCell"
    }

    @IBOutlet private weak var scrollView: UIScrollView!

    @IBOutlet private weak var labelTitle: UILabel!
    @IBOutlet private weak var labelSubtitle: UILabel!

    @IBOutlet private weak var collectionPlans: UICollectionView!

    @IBOutlet private weak var textAgreement: UITextView!

    @IBOutlet private weak var buttonPurchase: PIAButton!

    private var config: Config!
    private var allPlans: [PurchasePlan] = [.dummy(), .dummy()]
    private var selectedPlanIndex: Int = 0

    private var isExpired = false
    private var signupEmail: String?
    private var signupTransaction: (any InAppTransaction)?
    private var isPurchasing = false

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    static func with(config: Config) -> PurchaseViewController {
        let vc = StoryboardScene.Welcome.purchaseViewController.instantiate()
        vc.config = config
        return vc
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        assert(config != nil, "Config not propagated in PurchaseViewController")

        isExpired = config.isExpired

        styleButtons()

        collectionPlans.isUserInteractionEnabled = false

        self.navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: Theme.current.palette.navigationBarBackIcon?.withRenderingMode(.alwaysOriginal),
            style: .plain,
            target: self,
            action: #selector(back(_:))
        )
        self.navigationItem.leftBarButtonItem?.accessibilityLabel = L10n.Welcome.Redeem.Accessibility.back

        if isExpired {
            labelTitle.text = L10n.Welcome.Upgrade.title
            labelTitle.textAlignment = .center
            labelSubtitle.text = ""
        } else {
            labelTitle.text = L10n.Welcome.Purchase.title
            labelSubtitle.text = L10n.Welcome.Purchase.subtitle
        }
        textAgreement.attributedText = Theme.current.agreementText(
            withMessage: L10n.Welcome.Agreement.message(""),
            tos: L10n.Welcome.Agreement.Message.tos,
            tosUrl: Client.configuration.tosUrl,
            privacy: L10n.Welcome.Agreement.Message.privacy,
            privacyUrl: Client.configuration.privacyUrl
        )

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(productsDidFetch(notification:)), name: .__InAppDidFetchProducts, object: nil)

    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        if let products = config.accountProvider.planProducts {
            refreshPlans(products)
        } else {
            disableInteractions(fully: false)
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        NotificationCenter.default.removeObserver(self)
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if (segue.identifier == StoryboardSegue.Welcome.signupViaPurchaseSegue.rawValue) {
            let nav = segue.destination as! UINavigationController
            let vc = nav.topViewController as! SignupInProgressViewController

            guard let email = signupEmail else {
                log.error("Signing up and signupEmail is not set")
                return
            }
            var metadata = SignupMetadata(email: email)
            metadata.title = L10n.Signup.InProgress.title
            metadata.bodySubtitle = L10n.Signup.InProgress.message
            vc.config = SignupInProgressViewController.Config(
                metadata: metadata,
                accountProvider: config.accountProvider,
                signupRequest: SignupRequest(email: email, transaction: signupTransaction),
                completionDelegate: config.completionDelegate,
            )
            // The app's provider, not `config.accountProvider`: on the trial upgrade that one is
            // ephemeral and can't update the account.
            let accountProvider = Client.providers.accountProvider
            vc.onNeedsEmail = { [weak nav, weak completionDelegate = config.completionDelegate] user in
                guard let nav else { return }
                let coordinator = AddEmailAfterPurchaseCoordinator(
                    user: user,
                    accountProvider: accountProvider,
                    navigation: nav
                )
                Task { @MainActor in
                    guard case .finished(let topViewController)? = await coordinator.startAsync() else { return }
                    completionDelegate?.welcomeDidSignup(withUser: user, topViewController: topViewController)
                }
            }
        }
    }

    // MARK: Actions

    @IBAction func confirmPlan() {

        /**
        self.performSegue(withIdentifier: StoryboardSegue.Welcome.confirmPurchaseVPNPlanSegue.rawValue,
                          sender: nil)
            **/

        if selectedPlanIndex < allPlans.count {
            let plan = allPlans[selectedPlanIndex]
            self.startPurchaseProcessWithEmail("", andPlan: plan)
        }
    }

    private func startPurchaseProcessWithEmail(
        _ email: String,
        andPlan plan: PurchasePlan
    ) {
        //textEmail.text = email
        log.debug("Will purchase plan: \(plan.product)")

        isPurchasing = true
        disableInteractions(fully: true)
        self.showLoadingAnimation()

        Task { [weak self] in
            guard let self else { return }

            let result = await config.accountProvider.purchase(plan: plan.plan)

            self.isPurchasing = false
            self.enableInteractions()
            self.hideLoadingAnimation()

            switch result {
            case .failure(.userCancelled):
                break
            case .failure(.purchasePending):
                log.debug("Purchase is pending external approval")
                Macros.displayImageNote(
                    withImage: Asset.iconWarning.image,
                    message: ClientError.purchasePending.localizedDescription
                )
            case .failure(let error):
                let message = error.localizedDescription
                log.error("Purchase failed (error: \(error))")
                Macros.displayImageNote(
                    withImage: Asset.iconWarning.image,
                    message: message
                )
            case .success(let transaction):
                self.signupEmail = email
                self.signupTransaction = transaction
                self.perform(segue: StoryboardSegue.Welcome.signupViaPurchaseSegue)
            }
        }
    }

    private func refreshPlans(_ plans: [Plan: any InAppProduct]) {
        if let yearly = plans[.yearly] {
            let purchase = PurchasePlan(
                plan: .yearly,
                product: yearly,
                monthlyFactor: 12.0
            )

            purchase.title = L10n.Welcome.Plan.Yearly.title
            purchase.detail = L10n.Welcome.Plan.Yearly.detailFormat(purchase.priceString)
            purchase.bestValue = true

            allPlans[0] = purchase

            textAgreement.attributedText = Theme.current.agreementText(
                withMessage: L10n.Welcome.Agreement.message(purchase.priceString),
                tos: L10n.Welcome.Agreement.Message.tos,
                tosUrl: Client.configuration.tosUrl,
                privacy: L10n.Welcome.Agreement.Message.privacy,
                privacyUrl: Client.configuration.privacyUrl
            )
        }
        if let monthly = plans[.monthly] {
            let purchase = PurchasePlan(
                plan: .monthly,
                product: monthly,
                monthlyFactor: 1.0
            )
            purchase.title = L10n.Welcome.Plan.Monthly.title
            purchase.bestValue = false

            allPlans[1] = purchase
        }

        DispatchQueue.main.async { [weak collectionPlans, selectedPlanIndex] in
            guard let collectionPlans else { return }
            collectionPlans.isUserInteractionEnabled = true
            collectionPlans.reloadData()
            collectionPlans.selectItem(at: IndexPath(row: selectedPlanIndex, section: 0), animated: false, scrollPosition: [])
        }
    }

    private func disableInteractions(fully: Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.showLoadingAnimation()
        }
        collectionPlans.isUserInteractionEnabled = false
        if fully {
            parent?.view.isUserInteractionEnabled = false
        }
    }

    private func enableInteractions() {
        if !isPurchasing {  //dont reenable the screen if we are still purchasing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.hideLoadingAnimation()
            }
            collectionPlans.isUserInteractionEnabled = true
            parent?.view.isUserInteractionEnabled = true
        }
    }

    // MARK: Notifications

    @objc private func productsDidFetch(notification: Notification) {
        let products: [Plan: any InAppProduct] = notification.userInfo(for: .products)
        refreshPlans(products)
        enableInteractions()
    }

    // MARK: Restylable

    override func viewShouldRestyle() {
        super.viewShouldRestyle()
        Theme.current.applyNavigationBarStyle(to: self)
        Theme.current.applyPrincipalBackground(view)
        Theme.current.applyPrincipalBackground(scrollView)
        Theme.current.applyPrincipalBackground(collectionPlans)
        Theme.current.applyTitle(labelTitle, appearance: .dark)
        Theme.current.applySubtitle(labelSubtitle)
        Theme.current.applyLinkAttributes(textAgreement)
    }

    private func styleButtons() {
        buttonPurchase.setRounded()
        buttonPurchase.style(style: TextStyle.Buttons.piaGreenButton)
        if !isExpired {
            buttonPurchase.setTitle(L10n.Signup.Purchase.Subscribe.now.uppercased(), for: [])
        } else {
            buttonPurchase.setTitle(L10n.Welcome.Upgrade.Renew.now.uppercased(), for: [])
        }
    }

}

extension PurchaseViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return allPlans.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let plan = allPlans[indexPath.row]
        let cell = collectionPlans.dequeueReusableCell(withReuseIdentifier: Cells.plan, for: indexPath) as! PurchasePlanCell
        cell.fill(plan: plan)
        cell.isSelected = (indexPath.row == selectedPlanIndex)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        selectedPlanIndex = indexPath.row
    }
}

extension PurchaseViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let itemWidth = collectionView.bounds.size.width
        let itemHeight = (collectionView.bounds.size.height - 13) / 2.0
        return CGSize(
            width: itemWidth,
            height: itemHeight)
    }
}

extension PurchaseViewController: UITextViewDelegate {
    func textView(_ textView: UITextView, shouldInteractWith URL: URL, in characterRange: NSRange) -> Bool {
        return true
    }
}

extension PurchaseViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        //if (textField == textEmail) {
        //    signUp(nil)
        //}
        return true
    }
}

extension PurchaseViewController {
    struct Config {
        /// Show variations based on the user expiration.
        let isExpired: Bool
        let accountProvider: AccountProvider
        weak var completionDelegate: WelcomeCompletionDelegate?
    }
}
