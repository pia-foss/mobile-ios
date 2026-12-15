import Foundation

public class ServerProviderFactory {
    public static func makeDefaultServerProvider() -> ServerProvider {
        DefaultServerProvider(dedicatedIPServerMapper: makeDedicatedIPServerMapper())
    }

    static func makeDedicatedIPServerMapper() -> DedicatedIPServerMapperType {
        DedicatedIPServerMapper(dedicatedIPTokenHandler: makeDedicatedIPTokenHandler())
    }

    static func makeDedicatedIPTokenHandler() -> DedicatedIPTokenHandlerType {
        DedicatedIPTokenHandler(secureStore: { Client.database.secure })
    }
}
