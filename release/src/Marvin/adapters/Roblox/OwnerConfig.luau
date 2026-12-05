--!nonstrict
-- Owner-controlled capability switches for THIS experience's servers.
-- These are separate from each player's own consent: a capability enabled
-- here still does nothing until a player opts in, and player consent can
-- never enable a capability the owner disabled.
--
--   allowRead     players may read the public directory after opting in
--   allowPublish  this server may broadcast its tagged eggs after a player
--                 opts in to sharing (OFF by default: publishing is the
--                 privacy-sensitive direction)
--   allowJoin     players may request a teleport to a listed public server
return {
    allowRead = true,
    allowPublish = false,
    allowJoin = true,
    publishIntervalSeconds = 15,
}
