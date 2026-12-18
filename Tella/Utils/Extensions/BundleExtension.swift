//
//  Copyright © 2022 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import Foundation

var bundleKey: UInt8 = 0

class AnyLanguageBundle: Bundle {
    
    /// Shows English for texts not translated yet
    private static let englishBundle = Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:))
    
    override func localizedString(forKey key: String,
                                  value: String?,
                                  table tableName: String?) -> String {
        
        let text: String
        if let path = objc_getAssociatedObject(self, &bundleKey) as? String,
           let bundle = Bundle(path: path) {
            text = bundle.localizedString(forKey: key, value: nil, table: tableName)
        } else {
            text = super.localizedString(forKey: key, value: nil, table: tableName)
        }
        
        // Not translated yet: the text is empty or missing (iOS then returns the key).
        guard text.isEmpty || text == key else { return text }
        return Self.englishBundle?.localizedString(forKey: key, value: value, table: tableName) ?? value ?? key
    }
}

extension Bundle {
    
    class func setLanguage(_ language: String) {
        
        defer {
            object_setClass(Bundle.main, AnyLanguageBundle.self)
        }
        
        objc_setAssociatedObject(Bundle.main, &bundleKey,    Bundle.main.path(forResource: language, ofType: "lproj"), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
    
}

