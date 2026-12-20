import SwiftUI
import UIKit

struct ZoomCanvas<Content:View>: UIViewRepresentable {
    @Binding var zoom: Double
    var size: CGSize
    var navigationEnabled: Bool
    @ViewBuilder var content: () -> Content
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context:Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.delegate = context.coordinator
        scroll.minimumZoomScale = 0.5; scroll.maximumZoomScale = 5
        scroll.bouncesZoom = true; scroll.delaysContentTouches = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.backgroundColor = UIColor(Color(hex:0xE4E2DC))
        scroll.accessibilityIdentifier = "editor.canvas"
        let host = UIHostingController(rootView:content())
        host.view.backgroundColor = .clear
        context.coordinator.host = host
        scroll.addSubview(host.view)
        context.coordinator.configure(scroll,size:size)
        return scroll
    }
    func updateUIView(_ scroll:UIScrollView,context:Context) {
        let c = context.coordinator; c.parent = self; c.host?.rootView = content()
        if c.baseSize != size { c.configure(scroll,size:size) }
        scroll.panGestureRecognizer.isEnabled = navigationEnabled
        scroll.pinchGestureRecognizer?.isEnabled = navigationEnabled
        if !scroll.isZooming && abs(scroll.zoomScale-CGFloat(zoom)) > 0.01 { scroll.setZoomScale(CGFloat(zoom),animated:false) }
        c.center(scroll)
    }
    final class Coordinator: NSObject, UIScrollViewDelegate {
        var parent: ZoomCanvas
        var host: UIHostingController<Content>?
        var baseSize = CGSize.zero
        init(_ parent:ZoomCanvas) { self.parent = parent }
        func configure(_ scroll:UIScrollView,size:CGSize) {
            baseSize = size
            scroll.setZoomScale(1,animated:false)
            host?.view.frame = CGRect(origin:.zero,size:size)
            scroll.contentSize = size
            scroll.setZoomScale(CGFloat(parent.zoom),animated:false)
            center(scroll)
        }
        func viewForZooming(in scrollView:UIScrollView) -> UIView? { host?.view }
        func scrollViewDidZoom(_ scrollView:UIScrollView) {
            center(scrollView)
            if scrollView.isZooming {
                let value = Double(scrollView.zoomScale)
                DispatchQueue.main.async { [weak self] in self?.parent.zoom = value }
            }
        }
        func scrollViewDidEndZooming(_ scrollView:UIScrollView,with view:UIView?,atScale scale:CGFloat) {
            DispatchQueue.main.async { [weak self] in self?.parent.zoom = Double(scale) }; center(scrollView)
        }
        func center(_ scroll:UIScrollView) {
            let x = max(16,(scroll.bounds.width-scroll.contentSize.width)/2)
            let y = max(16,(scroll.bounds.height-scroll.contentSize.height)/2)
            scroll.contentInset = UIEdgeInsets(top:y,left:x,bottom:y,right:x)
            scroll.accessibilityValue = String(format:"zoom=%.2f",scroll.zoomScale)
        }
    }
}
