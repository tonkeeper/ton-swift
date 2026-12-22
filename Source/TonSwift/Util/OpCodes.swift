public enum OpCodes: Sendable {
  public static let OUT_ACTION_SEND_MSG_TAG: Int32 = 0x0ec3c86d
  public static let SIGNED_EXTERNAL: Int32 = 0x7369676e
  public static let SIGNED_INTERNAL: Int32 = 0x73696e74
  public static let JETTON_TRANSFER: Int32 = 0xf8a7ea5
  public static let NFT_TRANSFER: Int32 = 0x5fcc3d14
  public static let STONFI_SWAP: Int32 = 0x25938561
  public static let STONFI_SWAP_V2: Int32 = 0x6664de2a
  public static let CHANGE_DNS_RECORD: Int32 = 0x4eb1f0f9
  public static let LIQUID_TF_DEPOSIT: Int32 = 0x47d54391
  public static let LIQUID_TF_BURN: Int32 = 0x595f07bc
  public static let WHALES_DEPOSIT: Int32 = 2077040623
  public static let WHALES_WITHDRAW: UInt32 = 3665837821
  public static let ENCRYPTED_COMMENT: Int32 = 0x2167da4b
  public static let GASLESS: Int = 0x878da6e3
  public static let SIGN_DATA: Int = 0x75569022
}
