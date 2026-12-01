--!nonstrict
--[[
    MARVIN gate policy (pure).

    Replaces the blocking key check in the deployed build
    (`UNKNOWN.lua` @ FINDER/SCRIPT, payload lines 2985-3072), where any failure
    of `POST https://unknown-keys.unknownsystem.workers.dev/api/check` leaves the
    key window on screen and `startUnknown()` is never called -- the script is
    unusable until the Worker answers again.

    Policy, in one sentence: **fail open, visibly, and stop only on an explicit
    rejection.**

        allow  (200 + {ok=true})        -> run, remember the key
        block  (400/401/403)            -> stay on the gate, show the reason
        transient (throw/timeout/5xx/429/malformed)
                                        -> retry with backoff; after
                                           `maxTransient` consecutive failures run
                                           in GRACE mode (banner, key not saved)
        live revocation (blocked while running)
                                        -> stop the session

    Nothing here touches the network, the clock, the UI or the filesystem: the
    caller passes an attempt table in and gets a verdict table out.
]]

local keygate = {}

keygate.DEFAULTS = {
    revalidateSeconds = 30, -- same cadence as the current 30 s re-check loop
    maxTransient = 3, -- consecutive transport failures before GRACE
    backoffBase = 2, -- seconds, doubled per consecutive failure
    backoffMax = 16,
    graceEnabled = true, -- false = old (bricking) behaviour
    keyMaxLength = 128,
}

keygate.STATE = {
    PENDING = "pending",
    ALLOWED = "allowed",
    GRACE = "grace",
    BLOCKED = "blocked",
}

keygate.MESSAGE = {
    granted = "Access granted.",
    denied = "Invalid, expired, or already used by another account.",
    invalid = "Invalid key.",
    malformed = "The key was rejected as malformed.",
    noTransport = "This executor cannot make HTTP requests.",
    noResponse = "No response from the key server.",
    threw = "Connection failed.",
    unexpected = "The key server returned an unexpected answer.",
    busy = "The key server is busy.",
    grace = "VERIFICATION UNAVAILABLE - RUNNING IN GRACE MODE",
    pending = "Checking access...",
}

--- Trim, drop control characters and cap the length. Keys are case-sensitive,
--- so unlike licence keys nothing is upper-cased here.
function keygate.sanitizeKey(raw: any): string
    if type(raw) ~= "string" then
        return ""
    end
    local text = string.gsub(raw, "[%z\1-\31\127]", "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    if #text > keygate.DEFAULTS.keyMaxLength then
        text = string.sub(text, 1, keygate.DEFAULTS.keyMaxLength)
    end
    return text
end

--- Turn one raw HTTP attempt into a verdict. Never throws.
--- attempt = { ok = boolean, status = number?, body = table?, retryAfter = number?, error = string? }
function keygate.classify(attempt: any)
    local a = attempt or {}
    if a.ok == false then
        return { kind = "transient", message = a.error or keygate.MESSAGE.threw }
    end
    local status = tonumber(a.status)
    if status == nil then
        return { kind = "transient", message = keygate.MESSAGE.noResponse }
    end
    local body = a.body
    if status == 200 then
        if type(body) == "table" and body.ok == true then
            return { kind = "allow", message = keygate.MESSAGE.granted, body = body }
        end
        return { kind = "transient", message = keygate.MESSAGE.unexpected }
    elseif status == 403 then
        local reason = type(body) == "table" and type(body.error) == "string" and body.error or nil
        return { kind = "block", message = reason or keygate.MESSAGE.denied }
    elseif status == 401 then
        return { kind = "block", message = keygate.MESSAGE.invalid }
    elseif status == 400 then
        return { kind = "block", message = keygate.MESSAGE.malformed }
    elseif status == 429 then
        return {
            kind = "transient",
            message = keygate.MESSAGE.busy,
            retryAfter = tonumber(a.retryAfter) or 24,
        }
    elseif status >= 500 then
        return { kind = "transient", message = string.format("Key server error (%d).", status) }
    end
    return { kind = "transient", message = string.format("Unexpected reply (%d).", status) }
end

local Gate = {}
Gate.__index = Gate

--- options: transport (unused here), now, revalidateSeconds, maxTransient,
--- backoffBase, backoffMax, graceEnabled, hasTransport (boolean, optional)
function keygate.new(options: any?)
    local o = options or {}
    local self = setmetatable({}, Gate)
    self.revalidateSeconds = tonumber(o.revalidateSeconds) or keygate.DEFAULTS.revalidateSeconds
    self.maxTransient = tonumber(o.maxTransient) or keygate.DEFAULTS.maxTransient
    self.backoffBase = tonumber(o.backoffBase) or keygate.DEFAULTS.backoffBase
    self.backoffMax = tonumber(o.backoffMax) or keygate.DEFAULTS.backoffMax
    self.graceEnabled = o.graceEnabled ~= false
    self.hasTransport = o.hasTransport ~= false
    self.state = keygate.STATE.PENDING
    self.key = ""
    self.message = keygate.MESSAGE.pending
    self.transient = 0
    self.nextCheckAt = nil
    self.lastOkAt = nil
    return self
end

--- Seed a previously saved key ("" when there is none).
function Gate:restoreKey(raw: any)
    self.key = keygate.sanitizeKey(raw)
    return self.key
end

function Gate:setKey(raw: any)
    self.key = keygate.sanitizeKey(raw)
    return self.key
end

function Gate:hasKey(): boolean
    return #self.key > 0
end

--- True while the product may run: verified, or explicitly degraded.
function Gate:shouldRun(): boolean
    return self.state == keygate.STATE.ALLOWED or self.state == keygate.STATE.GRACE
end

--- Persist a key only after the server accepted it.
function Gate:shouldPersist(): boolean
    return self.state == keygate.STATE.ALLOWED and #self.key > 0
end

function Gate:isBlocked(): boolean
    return self.state == keygate.STATE.BLOCKED
end

function Gate:inGrace(): boolean
    return self.state == keygate.STATE.GRACE
end

--- Banner text for the running session, or nil when there is nothing to say.
function Gate:banner(): string?
    if self.state == keygate.STATE.GRACE then
        return keygate.MESSAGE.grace
    elseif self.state == keygate.STATE.BLOCKED then
        return self.message
    end
    return nil
end

--- Text for the gate window status line.
function Gate:statusText(): string
    if self.state == keygate.STATE.PENDING then
        return self.message
    end
    return self.message
end

--- Seconds until the next check (nil = do not check again).
function Gate:wait(now: number): number?
    if self.nextCheckAt == nil then
        return nil
    end
    local delta = self.nextCheckAt - now
    return delta > 0 and delta or 0
end

--- Apply one verdict. Returns { state, changed, stop, message, retryAfter }.
--- `stop` is true only when a running session must end (explicit rejection).
function Gate:apply(verdict: any, now: number)
    local v = verdict or {}
    local before = self.state
    local stop = false

    if v.kind == "allow" then
        self.transient = 0
        self.state = keygate.STATE.ALLOWED
        self.message = v.message or keygate.MESSAGE.granted
        self.lastOkAt = now
        self.nextCheckAt = now + self.revalidateSeconds
    elseif v.kind == "block" then
        self.state = keygate.STATE.BLOCKED
        self.message = v.message or keygate.MESSAGE.denied
        self.nextCheckAt = nil
        stop = before == keygate.STATE.ALLOWED or before == keygate.STATE.GRACE
    else
        self.transient += 1
        local wait = self.backoffBase * (2 ^ (self.transient - 1))
        if wait > self.backoffMax then
            wait = self.backoffMax
        end
        if v.retryAfter and v.retryAfter > wait then
            wait = v.retryAfter
        end
        self.nextCheckAt = now + wait
        self.message = v.message or keygate.MESSAGE.threw

        if before == keygate.STATE.ALLOWED or before == keygate.STATE.GRACE then
            -- a hiccup must never interrupt or newly degrade a session that was
            -- already cleared; the next verdict decides
            self.state = before
        elseif self.transient >= self.maxTransient and self.graceEnabled then
            self.state = keygate.STATE.GRACE
            self.message = keygate.MESSAGE.grace
        else
            self.state = keygate.STATE.PENDING
        end
    end

    return {
        state = self.state,
        changed = self.state ~= before,
        stop = stop,
        message = self.message,
        retryAfter = self.nextCheckAt and self.nextCheckAt - now or nil,
    }
end

--- Convenience: classify + apply in one call.
function Gate:check(attempt: any, now: number)
    return self:apply(keygate.classify(attempt), now)
end

--- The snapshot other code (banner, diagnostics) can read.
function Gate:snapshot()
    return {
        state = self.state,
        message = self.message,
        transient = self.transient,
        nextCheckAt = self.nextCheckAt,
        lastOkAt = self.lastOkAt,
        keyLength = #self.key,
        grace = self.state == keygate.STATE.GRACE,
    }
end

return keygate
