-- KIKI MENU pour GTA VI (VISE) - V3
-- le menu commun des mods de kiki et zdix : chapitres, voitures, mapping, feux d'artifice
--   F8 : ouvrir / fermer ; fleches + Entree pour choisir (manette : LB + croix haut, puis croix + A, B = retour)
--   la touche se change dans "Regler vos touches"
-- Les mods se declarent tout seuls (vise.exports "kiki.<mod>.fiche" et "kiki.<mod>.agir") : rien a modifier ici pour en ajouter un.
local ORIGINE = 0x77
local I = vise.input
local X: any = (vise :: any).exports
local touche, langue = ORIGINE, 1

local NOMS: { [number]: string } = { [0x2D] = "INSER", [0x2E] = "SUPPR", [0x24] = "DEBUT", [0x23] = "FIN", [0x21] = "PAGE HAUT", [0x22] = "PAGE BAS" }
for k = 0, 9 do
    NOMS[0x30 + k], NOMS[0x60 + k] = tostring(k), "NUM " .. k
end
for k = 0x41, 0x5A do
    NOMS[k] = string.char(k)
end
for k = 1, 12 do
    NOMS[0x6F + k] = "F" .. k
end
local PRISES: { [number]: boolean } = {} -- marcher, conduire, monter en voiture : on n'y touche pas
for _, c in { "W", "A", "S", "D", "Z", "Q", "F" } do
    PRISES[string.byte(c)] = true
end
pcall(function()
    local k = vise.storage.get("touche")
    if type(k) == "number" and NOMS[k] ~= nil and not PRISES[k] then
        touche = k
    end
    langue = if vise.storage.get("langue") == 2 then 2 else 1
end)
local function T(fr: string, en: string): string
    return if langue == 1 then fr else en
end

---------------------------------------------------------------- les mods installes
local ouvert, libere = false, 0.0 -- libere : les mods attendent un peu apres la fermeture (la touche est encore enfoncee)
if type(X) == "table" then
    X.provide("kiki.menu", function()
        return { v = 3, ouvert = ouvert or libere > 0, langue = langue, touche = NOMS[touche] }
    end)
end
local mods: { any } = {} -- { id, fiche }
local function lire()
    mods = {}
    if type(X) ~= "table" then
        return
    end
    for _, n in X.list() do
        local id = string.match(n, "^kiki%.([%w_]+)%.fiche$")
        if id ~= nil then
            local ok, f = pcall(X.call, n, langue)
            if ok and type(f) == "table" and type(f.lignes) == "table" then
                table.insert(mods, { id = id, f = f })
            end
        end
    end
    table.sort(mods, function(a, b)
        return a.id < b.id
    end)
end
local function rubrique(r: string): { any }
    local l = {}
    for _, m in mods do
        if m.f.rubrique == r then
            table.insert(l, m)
        end
    end
    return l
end
local function agir(m: any, id: string, val: any)
    local ok, e = pcall(X.call, "kiki." .. m.id .. ".agir", id, val)
    if not ok then
        vise.log("kiki: " .. tostring(e))
    end
end

---------------------------------------------------------------- les pages
local page, qui = "accueil", "" -- accueil, voitures, mapping, touches, options, mod
local ligne = 1
local places: { [string]: number } = {}
local chap, chap_avant, glisse, fin_vue = 1, 1, 1.0, -1
local attend, attend_t, note, note_t = nil :: any, 0.0, "", 0.0
local NOMS_CHAPITRES = { { "L'INVASION", "THE INVASION" }, { "LA TRAQUE", "THE HUNT" }, { "L'ENLÈVEMENT", "THE ABDUCTION" } } -- les chapitres deja sortis

local function fermer()
    ouvert, libere, attend = false, 0.25, nil
end
local function aller(p: string, q: string?)
    places[page .. qui] = ligne
    page, qui = p, q or ""
    ligne = places[page .. qui] or 1
end
local function retour()
    if page == "mod" then
        local p = "voitures" -- la page d'ou l'on vient ; les feux d'artifice sont directement a l'accueil
        for _, m in mods do
            if m.id == qui then
                p = if m.f.rubrique == "feux" then "accueil" elseif m.f.rubrique == "mapping" then "mapping" else p
            end
        end
        aller(p)
    elseif page ~= "accueil" then
        aller("accueil")
    else
        fermer()
    end
end
local function choisir_chapitre(n: number)
    if n ~= chap then
        chap_avant, chap, glisse = chap, n, 0
    end
end
-- le chapitre a montrer : celui d'apres le dernier termine
local function chapitres(): (any, number)
    local m = rubrique("chapitres")[1]
    return m, if m ~= nil then math.max(1, m.f.chapitres or 1) else 0
end
local function suivre()
    local m, n = chapitres()
    if m == nil then
        return
    end
    if m.f.etat ~= "rien" then
        choisir_chapitre(m.f.en_cours or 1)
    elseif (m.f.fini or 0) ~= fin_vue then
        fin_vue = m.f.fini or 0
        choisir_chapitre(math.clamp((m.f.dernier or 0) + 1, 1, n + 1))
    end
end

local function du_mod(l: { any }, m: any, prefixe: string, touches: boolean)
    for _, q in m.f.lignes do
        if (q.genre == "touche") ~= touches then
            continue
        end
        table.insert(l, { t = prefixe .. q.texte, v = if q.genre == "touche" then (if attend ~= nil and attend.id == q.id and attend.m.id == m.id then T("Appuie…", "Press…") elseif q.vk > 0 then NOMS[q.vk] or "?" else T("Aucune", "None")) else q.valeur,
            choix = q.genre == "choix", gris = q.gris, aide = q.aide, fort = q.ferme, f = function(k: number)
                if q.genre == "touche" then
                    attend, attend_t, note_t = { id = q.id, m = m, vide = q.vide, vk = q.vk }, 8, 0
                else
                    agir(m, q.id, k)
                    if q.ferme then
                        fermer()
                    end
                end
            end })
    end
end
-- un chapitre pas installe : deja sorti (a telecharger) ou pas encore
local function titre_absent(): string
    return if chap <= #NOMS_CHAPITRES then T("CHAPITRE " .. chap .. " À TÉLÉCHARGER", "GET CHAPTER " .. chap) else T("BIENTÔT DISPONIBLE", "COMING SOON")
end
local function aide_absent(): string
    return if chap <= #NOMS_CHAPITRES then T("Gratuit sur gta6-mods.fr, dans mes autres mods", "Free on gta6-mods.fr, in my other mods") else T("Le chapitre " .. chap .. " arrive dans une prochaine mise à jour", "Chapter " .. chap .. " is coming in a future update")
end
local function lignes(): { any }
    local l: { any } = {}
    if page == "accueil" then
        local m, n = chapitres()
        local e = if m ~= nil then m.f.etat else "rien"
        if m == nil then
            table.insert(l, { t = if chap == 1 then T("INSTALLER LE CHAPITRE 1", "GET CHAPTER 1") else titre_absent(), gris = chap > 1, fort = true, chap = true, page = chap == 1,
                aide = if chap == 1 then T("Mod à part et gratuit. Entrée : comment l'installer", "Separate free mod. Enter: how to install it") else aide_absent(), f = function()
                    aller("installer")
                    ligne = 5 -- sur Retour
                end })
        elseif e == "rien" and chap <= n then
            table.insert(l, { t = T("LANCER LE CHAPITRE ", "START CHAPTER ") .. chap, fort = true, chap = true, aide = T("Gauche / droite : changer de chapitre", "Left / right: change chapter"), f = function()
                agir(m, "lancer", chap)
                fermer()
            end })
        elseif e == "rien" then
            table.insert(l, { t = titre_absent(), gris = true, fort = true, chap = true, aide = aide_absent() })
        elseif e == "film" then
            table.insert(l, { t = T("PASSER L'ANIMATION", "SKIP THE CUTSCENE"), fort = true, chap = true, f = function()
                agir(m, "passer", 0)
                fermer()
            end })
        elseif e == "guerre" then
            table.insert(l, { t = T("ARRÊTER LE CHAPITRE ", "STOP CHAPTER ") .. chap, fort = true, chap = true, f = function()
                agir(m, "arreter", 0)
                fermer()
            end })
        else
            table.insert(l, { t = if e == "depart" then T("ILS S'EN VONT…", "THEY ARE LEAVING…") else T("CHARGEMENT…", "LOADING…"), gris = true, fort = true, chap = true })
        end
        table.insert(l, { t = T("Mods voiture", "Car mods"), page = true, f = function()
            aller("voitures")
        end })
        table.insert(l, { t = "Mapping", page = true, f = function()
            aller("mapping")
        end })
        local feux = rubrique("feux")[1] -- mod a part : pas installe, la page explique ou le prendre
        table.insert(l, { t = T("Feux d'artifice", "Fireworks"), page = true, f = function()
            if feux ~= nil then
                aller("mod", feux.id)
            else
                aller("feux")
                ligne = 5 -- sur Retour
            end
        end })
        table.insert(l, { t = T("Régler vos touches", "Set your keys"), page = true, f = function()
            aller("touches")
        end })
        table.insert(l, { t = "Options", page = true, f = function()
            aller("options")
        end })
        return l
    end
    if page == "voitures" or page == "mapping" then
        for _, m in rubrique(page) do
            table.insert(l, { t = m.f.titre, page = true, image = m.f.image, f = function()
                aller("mod", m.id)
            end })
        end
        if #l == 0 then
            table.insert(l, { t = if page == "mapping" then T("Bientôt disponible", "Coming soon") else T("Aucune voiture installée", "No car installed"), gris = true })
        end
    elseif page == "mod" then
        for _, m in mods do
            if m.id == qui then
                du_mod(l, m, "", false)
            end
        end
    elseif page == "feux" then
        for _, q in { { "1.  Va sur le site  gta6-mods.fr", "1.  Go to  gta6-mods.fr" }, { "2.  Cherche  Feux d'artifice, de kiki", "2.  Search  Feux d'artifice, by kiki" }, { "3.  Copie ses dossiers dans VODKA", "3.  Copy its folders into VODKA" }, { "4.  Relance le jeu : ils seront ici", "4.  Restart the game: they will be here" } } do
            table.insert(l, { t = T(q[1], q[2]), info = true, aide = T("Mod à part et gratuit : 12 feux et un événement de 2 minutes", "Separate free mod: 12 fireworks and a 2 minute event") })
        end
    elseif page == "installer" then
        for _, q in { { "1.  Va sur le site  gta6-mods.fr", "1.  Go to  gta6-mods.fr" }, { "2.  Cherche  Invasion extraterrestre", "2.  Search  Invasion extraterrestre" }, { "3.  Copie ses dossiers dans VODKA", "3.  Copy its folders into VODKA" }, { "4.  Relance le jeu : il sera ici", "4.  Restart the game: it will be here" } } do
            table.insert(l, { t = T(q[1], q[2]), info = true, aide = T("Installe ce mod, puis lance le chapitre 1 depuis ce menu", "Install this mod, then start chapter 1 from this menu") })
        end
    elseif page == "touches" then
        table.insert(l, { t = T("Ouvrir ce menu", "Open this menu"), fort = true, v = if attend ~= nil and attend.m == nil then T("Appuie…", "Press…") else NOMS[touche], f = function()
            attend, attend_t, note_t = { vk = touche }, 8, 0
        end })
        for _, m in mods do
            du_mod(l, m, m.f.titre .. " : ", true)
        end
        table.insert(l, { t = T("Remettre les touches d'origine", "Restore default keys"), f = function()
            touche = ORIGINE
            pcall(vise.storage.set, "touche", touche)
            for _, m in mods do
                agir(m, "origine", 0)
            end
            note, note_t = T("Touches d'origine remises", "Default keys restored"), 3
        end })
    else
        table.insert(l, { t = "Langue / Language", v = T("Français", "English"), choix = true, f = function()
            langue = 3 - langue
            pcall(vise.storage.set, "langue", langue)
        end })
        for _, m in rubrique("chapitres") do
            du_mod(l, m, "Invasion : ", false)
        end
    end
    table.insert(l, { t = T("Retour", "Back"), f = retour })
    return l
end

---------------------------------------------------------------- choisir une touche
local function qui_utilise(vk: number): string? -- le mod qui se sert deja de cette touche
    if vk == touche then
        return T("le menu", "the menu")
    end
    for _, m in mods do
        for _, q in m.f.lignes do
            -- deux voitures peuvent partager une touche de conduite (H : les feux de l'une ou de l'autre) ; un raccourci qui marche partout, non
            if q.genre == "touche" and q.vk == vk and (attend.m == nil or attend.vide or q.vide or attend.m.id == m.id) then
                return m.f.titre
            end
        end
    end
    return nil
end
local function capturer(dt: number)
    attend_t -= dt
    if attend_t <= 0 or I.just_pressed("BACKSPACE") or I.pad_just_pressed("B") then
        attend = nil
        return
    end
    for vk, nom in NOMS do
        if I.just_pressed(vk) then
            if attend.vide and vk == 0x2E then
                agir(attend.m, attend.id, 0)
                note, note_t, attend = T("Raccourci enlevé", "Shortcut removed"), 3, nil
                return
            end
            local deja = if PRISES[vk] then T("le jeu", "the game") elseif vk == attend.vk then nil else qui_utilise(vk)
            if deja ~= nil then
                note, note_t = nom .. T(" sert déjà pour ", " is already used by ") .. deja, 3
                return
            end
            if attend.m ~= nil then
                agir(attend.m, attend.id, vk)
            else
                touche = vk
                pcall(vise.storage.set, "touche", vk)
            end
            vise.log("kiki: touche " .. (attend.id or "menu") .. " = " .. nom)
            note, note_t, attend = T("C'est noté : touche ", "Saved: key ") .. nom, 3, nil
            return
        end
    end
end

---------------------------------------------------------------- a chaque image
local bloques: { number } = {}
for _, n in { "INPUT_PHONE", "INPUT_CELLPHONE_UP", "INPUT_CELLPHONE_DOWN", "INPUT_CELLPHONE_LEFT", "INPUT_CELLPHONE_RIGHT", "INPUT_CELLPHONE_SELECT", "INPUT_CELLPHONE_CANCEL", "INPUT_JUMP", "INPUT_ENTER", "INPUT_CHARACTER_WHEEL", "INPUT_HUD_SPECIAL", "INPUT_SPRINT", "INPUT_REVEAL_HUD", "INPUT_SELECT_RADAR_MODE", "INPUT_EXPAND_RADAR", "INPUT_REGULAR_RADAR", "INPUT_MULTIPLAYER_INFO", "INPUT_FRONTEND_DOWN", "INPUT_FRONTEND_UP", "INPUT_VEH_HEADLIGHT", "INPUT_VEH_EXIT" } do
    table.insert(bloques, vise.joaat(n))
end
local ok_ui, UI = pcall(function(): any
    return require("ui_kit")
end)
local function dire(s: string, ms: number)
    local v: any = vise
    if type(v.subtitle) == "table" and type(v.subtitle.show) == "function" then
        pcall(v.subtitle.show, s, ms)
    end
end
local anim, lu, panne = 0.0, 0.0, false
local salut, salut_t, bonjour = false, 0.0, 0.0
local D_t = 0.0 -- petit mouvement de la fleche
local vu = 0
-- vrai quand la partie est vraiment a l'ecran : ecran allume et camera de jeu sur le joueur depuis 2 s (avant, un message passerait inapercu). A appeler 2 fois par seconde.
local function arrive(): boolean
    local n = vise.native
    local ok, moi = pcall(n.call, "PLAYER::PLAYER_PED_ID", "->h")
    if not ok or type(moi) ~= "string" or not n.handle_valid(moi) then
        vu = 0
        return false
    end
    local a, x, y, z = pcall(n.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", moi, true)
    local b, cx, cy, cz = pcall(n.call, "CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
    local e1, allume = pcall(n.call, "CAMERA::IS_SCREEN_FADED_IN", "->b") -- ecran noir du chargement : non
    local e2, enjeu = pcall(n.call, "CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b") -- camera d'arrivee en ville : non
    local pres = a and b and type(x) == "number" and type(cx) == "number" and (x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2 < 400 and not (e1 and allume == false) and not (e2 and enjeu == false)
    vu = if pres then vu + 1 else 0
    return vu >= 4
end
local function accueillir(dt: number) -- un seul message, quand le joueur voit vraiment le jeu
    salut_t += dt
    if salut_t < 0.5 or not vise.native.available() then
        return
    end
    salut_t = 0
    if not arrive() then
        return
    end
    salut, bonjour = true, 12
    lire()
    vise.log("kiki: menu V3 pret, touche " .. NOMS[touche] .. ", " .. #mods .. " mods")
    if not ok_ui or type(X) ~= "table" then
        dire("KIKI MENU: install the full VISE 1.1.0, then restart the game / Installe VISE 1.1.0 en entier, puis relance le jeu", 15000)
    end
end
vise.on_tick(function(dt: number)
    note_t, libere, bonjour = math.max(0, note_t - dt), math.max(0, libere - dt), math.max(0, bonjour - dt)
    glisse = math.min(1, glisse + dt * 5)
    D_t = (D_t + dt * 4) % (2 * math.pi)
    if not salut then
        accueillir(dt)
    end
    if attend ~= nil then
        capturer(dt)
    elseif ok_ui and (I.just_pressed(touche) or (I.pad_is_down("LB") and I.pad_just_pressed("DPAD_UP"))) then
        if ouvert then
            fermer()
        else
            ouvert, lu, salut, bonjour = true, 0, true, 0
            page, qui, ligne = "accueil", "", 1
        end
    elseif ouvert then
        local l = lignes()
        ligne = math.clamp(ligne, 1, #l)
        local q = l[ligne]
        local k = if I.just_pressed("RIGHT") or I.pad_just_pressed("DPAD_RIGHT") then 1 elseif I.just_pressed("LEFT") or I.pad_just_pressed("DPAD_LEFT") then -1 else 0
        if I.just_pressed("DOWN") or I.pad_just_pressed("DPAD_DOWN") then
            ligne = ligne % #l + 1
        elseif I.just_pressed("UP") or I.pad_just_pressed("DPAD_UP") then
            ligne = (ligne - 2) % #l + 1
        elseif k ~= 0 and page == "accueil" then -- la fleche de la banniere
            local m, n = chapitres()
            if m == nil or m.f.etat == "rien" then
                choisir_chapitre(math.clamp(chap + k, 1, math.max(#NOMS_CHAPITRES, n + 1)))
                ligne = 1
            end
        elseif k ~= 0 and q.choix and not q.gris then
            q.f(k)
            lu = 0
        elseif k == -1 then
            retour()
        elseif I.just_pressed("ENTER") or I.pad_just_pressed("A") then
            if q.f ~= nil and not q.gris then
                q.f(1)
                lu = 0
            end
        elseif I.just_pressed("BACKSPACE") or I.pad_just_pressed("B") then
            retour()
        end
    end
    if ouvert then
        lu -= dt
        if lu <= 0 then
            lu = 0.1
            lire()
            suivre()
        end
        for _, a in bloques do
            pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, a, false)
        end
    end
    anim = math.clamp(anim + (if ouvert then dt else -dt) * 6, 0, 1)
    if ok_ui then
        local ok, e = pcall(UI.tick, dt)
        if not ok and not panne then
            panne = true
            vise.log("kiki: affichage " .. tostring(e))
        end
    end
end)

---------------------------------------------------------------- dessin
if not ok_ui then
    vise.log("kiki: ui_kit absent " .. tostring(UI))
    return
end
local D = UI.draw
-- LETTRES
-- Certaines lettres (e, o, i, u, a avec accent circonflexe, majuscules accentuees, guillemets) manquent dans la police du jeu.
-- Les demander fait refabriquer la police en pleine partie, et le jeu peut planter : on ecrit la lettre simple et on pose l'accent nous-memes.
local LETTRES: { [string]: string } = {
    ["À"] = "A", ["Â"] = "A^", ["Ä"] = "A", ["Ç"] = "C", ["É"] = "E", ["È"] = "E", ["Ê"] = "E^", ["Ë"] = "E", ["Î"] = "I^", ["Ï"] = "I",
    ["Ô"] = "O^", ["Ö"] = "O", ["Ù"] = "U", ["Û"] = "U^", ["Ü"] = "U", ["â"] = "a^", ["ê"] = "e^", ["ë"] = "e", ["î"] = "i^", ["ï"] = "i",
    ["ô"] = "o^", ["ù"] = "u", ["û"] = "u^", ["Œ"] = "OE", ["œ"] = "oe", ["«"] = '"', ["»"] = '"',
}
local function ecrire(D: any, s: string, x: number, y: number, o: any)
    local sur, chapeaux = "", {}
    for c in string.gmatch(s, "[\0-\127\194-\244][\128-\191]*") do
        local r = if #c == 1 or D.text_ready(c) then c else (LETTRES[c] or "?")
        if #r == 2 and string.sub(r, 2) == "^" then
            r = string.sub(r, 1, 1)
            table.insert(chapeaux, { sur, r })
        end
        sur ..= r
    end
    D.text(sur, x, y, o)
    if #chapeaux > 0 then
        local px = o.size
        local w = D.measure(sur, px, o.bold)
        local x0 = if o.align == "center" then x - w / 2 elseif o.align == "right" then x - w else x
        for _, q in chapeaux do
            local haut = string.upper(q[2]) == q[2]
            local cx = x0 + D.measure(q[1], px, o.bold) + D.measure(q[2], px, o.bold) / 2
            D.text("^", cx, y + px * (if haut then -0.2 else 0.02), { size = px * 0.8, bold = o.bold, align = "center", color = o.color })
        end
    end
end
local X0, Y0, LARG, TETE, HL = 60, 90, 500, 104, 44 -- TETE : la banniere KIKI MENU, tout en haut
local BAN = 112 -- l'image du chapitre ou de la voiture, sous la banniere
local CADRE: { [string]: number } = { chapitre3 = 0.3 } -- haut de la partie montree de l'image
local function image(nom: string, x: number, y: number, a: number)
    local p = D.picture("sounds/kiki/" .. nom .. ".png")
    if p == nil and nom ~= "fond" then
        p = D.picture("sounds/kiki/fond.png")
    end
    if p ~= nil then
        local v = CADRE[nom] or 0.2
        local g = if nom == "chapitre3" then 140 else 255 -- image claire : assombrie pour lire le titre
        D.image(p, x, y, LARG, BAN, { g, g, g, a }, { 0, v, 1, v + BAN * 1120 / (LARG * 440) })
    end
end
local function chevron(x: number, y: number, sens: number, a: number)
    D.shape(if sens > 0 then "chevron_right" else "chevron_left", x - 14, y - 14, 28, 28, { 255, 255, 255, a })
end
local function ombre(s: string, x: number, y: number, px: number, a: number, o: any?)
    local q = o or {}
    ecrire(D, s, x + 2, y + 2, { size = px, bold = q.bold, align = q.align, color = { 0, 0, 0, a * 0.75 } })
    ecrire(D, s, x, y, { size = px, bold = q.bold, align = q.align, color = { 255, 255, 255, a * (q.a or 1) } })
end
UI.hud(function(_dt: number)
    if bonjour > 0 and anim <= 0 then
                ombre(T("Touche " .. NOMS[touche] .. " : KIKI MENU (chapitres, voitures" .. ", feux d'artifice)", "Key " .. NOMS[touche] .. ": KIKI MENU (chapters, cars" .. ", fireworks)"), D.width() / 2, D.height() * 0.86, 28, math.min(1, bonjour), { align = "center" })
    end
    if anim <= 0 then
        return
    end
    local a = anim * anim * (3 - 2 * anim)
    local x, y = X0 - (1 - a) * 60, Y0
    local l = lignes()
    local sel = math.clamp(ligne, 1, #l)
    D.rect(x, y, LARG, TETE, { 8, 9, 12, a })
    local tete = D.picture("sounds/kiki/banniere.png")
    if tete ~= nil then
        D.image(tete, x, y, LARG, TETE, { 255, 255, 255, a })
    else
        ombre("KIKI MENU", x + 24, y + 30, 40, a, { bold = true })
    end
    y += TETE
    local ban = BAN
    if page == "accueil" then
        D.rect(x, y, LARG, BAN, { 8, 9, 12, a })
        local _, n = chapitres()
        local pas = (1 - glisse) * (1 - glisse)
        if pas > 0 then
            image("chapitre" .. chap_avant, x, y, a)
        end
        image("chapitre" .. chap, x, y, a * (1 - pas))
        local nom = NOMS_CHAPITRES[chap]
        ombre(T("CHAPITRE ", "CHAPTER ") .. chap, x + 24, y + BAN - 80, 40, a, { bold = true })
        ombre(if nom ~= nil then T(nom[1], nom[2]) else T("À VENIR", "COMING SOON"), x + 25, y + BAN - 34, 19, a, { a = 0.85 })
        local bouge = math.sin(D_t) * 3
        if chap < math.max(#NOMS_CHAPITRES, n + 1) then -- petite fleche vers le chapitre suivant
            local s = chap + 1
            ombre(T("CHAPITRE ", "CHAPTER ") .. s, x + LARG - 46, y + 16, 17, a, { bold = true, align = "right" })
            if s > math.max(1, n) then
                ombre(if s <= #NOMS_CHAPITRES then T("à télécharger", "to download") else T("à venir", "coming soon"), x + LARG - 46, y + 38, 15, a, { align = "right", a = 0.8 })
            end
            chevron(x + LARG - 24 + bouge, y + 36, 1, a)
        end
        if chap > 1 then
            chevron(x + 34 - bouge, y + 18, -1, a)
        end
    else
        local titre = if page == "voitures" then T("MODS VOITURE", "CAR MODS") elseif page == "mapping" then "MAPPING" elseif page == "installer" then T("CHAPITRE 1", "CHAPTER 1") elseif page == "feux" then T("FEUX D'ARTIFICE", "FIREWORKS") elseif page == "touches" then T("VOS TOUCHES", "YOUR KEYS") else "OPTIONS"
        local img = l[sel].image or (if page == "installer" then "chapitre1" else nil)
        for _, m in mods do
            if page == "mod" and m.id == qui then
                titre, img = string.upper(m.f.titre), m.f.image
            end
        end
        if img ~= nil then
            D.rect(x, y, LARG, BAN, { 8, 9, 12, a })
            image(img, x, y, a)
            ombre(titre, x + 24, y + BAN - 50, 34, a, { bold = true })
        else -- pas d'image : juste le titre
            ban = 48
            D.rect(x, y, LARG, ban, { 8, 9, 12, 0.96 * a })
            ombre(titre, x + 24, y + 11, 26, a, { bold = true })
        end
    end
    local vus = math.min(#l, 11)
    local haut = math.clamp(sel - 6, 0, #l - vus)
    for i, q in l do
        if i <= haut or i > haut + vus then
            continue
        end
        local yy = y + ban + (i - 1 - haut) * HL
        local s = i == sel and not q.info
        D.rect(x, yy, LARG, HL, if s then { 244, 245, 247, 0.97 * a } else { 8, 9, 12, 0.86 * a })
        local g = if q.gris then 0.5 else 1
        local c = if s then { 12, 13, 17, a * (if q.gris then 0.6 else 1) } else { 240, 243, 246, a * g }
        ecrire(D, q.t, x + 24, yy + 10, { size = 22, bold = q.fort, color = c })
        if q.v ~= nil and q.v ~= "" then
            ecrire(D, if s and q.choix then "<  " .. q.v .. "  >" else q.v, x + LARG - 24, yy + 10, { size = 22, align = "right", color = c })
        elseif q.page then
            D.shape("chevron_right", x + LARG - 42, yy + HL / 2 - 9, 18, 18, c)
        end
    end
    local yb = y + ban + vus * HL
    D.rect(x, yb, LARG, 34, { 8, 9, 12, 0.96 * a })
    local bas = if note_t > 0 then note
        elseif attend ~= nil then T("Appuie sur la touche que tu veux", "Press the key you want") .. (if attend.vide then T("  (Suppr : aucune)", "  (Del: none)") else "")
        elseif l[sel].aide ~= nil then l[sel].aide
        else T("Flèches : choisir     Entrée : valider     " .. NOMS[touche] .. " : fermer", "Arrows: select     Enter: confirm     " .. NOMS[touche] .. ": close")
    ecrire(D, bas, x + 24, yb + 8, { size = 15, color = { 190, 197, 205, a } })
end)
