import Foundation

func label(_ korean:String, _ english:String) -> String {
    Bundle.main.preferredLocalizations.first == "ko" ? korean : english
}

func clockLabel(_ ms:Int) -> String {
    String(format:"%02ld:%02ld.%03ld",ms/60000,ms/1000%60,ms%1000)
}

func durationLabel(_ ms:Int,exact:Bool = true) -> String {
    if !exact && ms > 0 && ms < 1000 { return label("1초 미만","Under 1s") }
    let precision = !exact || ms%1000 == 0 ? 0 : ms%100 == 0 ? 1 : ms%10 == 0 ? 2 : 3
    return durationLabel(.milliseconds(ms),precision:precision)
}

func durationLabel(_ duration:Duration,precision:Int) -> String {
    duration.formatted(.units(allowed:[.hours,.minutes,.seconds],width:.narrow,
        fractionalPart:.show(length:precision)).locale(Locale(identifier:label("ko","en"))))
}
