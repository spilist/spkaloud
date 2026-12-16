import Foundation

func label(_ korean:String, _ english:String) -> String {
    Bundle.main.preferredLocalizations.first == "ko" ? korean : english
}
