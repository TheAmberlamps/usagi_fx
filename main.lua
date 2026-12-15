local tween = require "tween"
local dandelion = require "dandelion"
local gameW = usagi.GAME_W
local gridW = gameW / 16
local gameH = usagi.GAME_H
local gridH = gameH / 16
print("GAME_W: " .. gameW)
print("GAME_H: " .. gameH)
local drops = {currDrops = 1 , maxDrops = 50}
local dropsTween = tween.new(10, drops, {currDrops = drops.maxDrops}, 'inCubic')
local barsOffset = {x = 0}
local barsTween = nil --tween.new(2, barsOffset, {x = gameW * 2}, 'linear')

function _init()
  -- Live reload preserves globals across saved edits but resets locals.
  -- Stash mutable game state in a capitalized global like `State` so it
  -- survives reloads; F5 calls _init again to reset.
  State = {
    time = 0,
    raindrops = {},
    droplets = {},
    snowflakes = {},
    flakeNum = {
      currFlakes = 1,
      maxFlakes = 75
    },
    flakesTween = nil,
    raining = false,
    snowing = false,
    scrolling = true,
    agua = {},
    -- spr 1 to 5 for opaque water, 17 to 21 for semi-transparent
    aguaVals = {x = 0, y = 0, t = 0, spr = 17},
    worldPos = {x = 0, y = 0},
    map = {},
    upperMap = {},
    compDest = {
      x = 0,
      y = 0
    },
    scroll = {
      map = {},
      text = "this_is_the_test_text,_a_string_that_is_longer_than_can_be_supported_without_overrunning_the_scroll",--"this is the test text",
      width = 0,
      height = 0
    },
    fish = {}
  }
  State.flakesTween = tween.new(10, State.flakeNum, {currFlakes = State.flakeNum.maxFlakes}, 'inCubic')
  WaterBGInit()
  IslandMaker(200, 200, 4, 2)
  State.compDest.x = 200 + 4 / 2 * 16 + 16
  State.compDest.y = 200 + 2 / 2 * 16 + 16
  ScrollMaker(48, 32, 3, 5)
  FishMaker(48, 16, 22)
end

function Rain(dt)

  -- use an easing function to go from a handful of drops to proper rainfall
  while #State.raindrops < drops.currDrops do
    -- 95 is an offset to make sure the rain spawns in from offscreen properly
    -- well, "properly"... if I change xE and alter the angle the rain comes down at, this would need to be changed to account for that
    local startPoint = math.random(gameW + 95)
    -- OK... step 1: Use math.atan2 to describe the line and get an angle
    -- atan2 is deprecated, just use atan
    -- step 2: Use usagi.vec_from_angle to get a vector as an {x, y}
    -- step 3: Run it through math.atan to get a velocity
    -- step 4: Move raindrop using velocity
    -- step 5: Change to a splash when raindrop reaches a certain point
    -- step 6: Remove raindrop when splash animation is complete
    local raindrop = {
      xS = startPoint,
      yS = -10,
      xE = startPoint - 5,
      yE = 0,
      rad = 5,
      splashPoint = math.random(gameH + 10),
      splashing = false
    }
    local step1 = math.atan(raindrop.yS - raindrop.yE, raindrop.xS - raindrop.xE)
    local getVec = util.vec_from_angle(step1, 150)
    raindrop.vel = getVec
    table.insert(State.raindrops, raindrop)
  end

  function Splash(x, y, num)
    for i=1, num do
      local droplet = {
        x = x,
        y = y,
        xVel = math.random(-1, 1) / 2,
        yVel = -math.random(1, 2) / 1.25,
        grav = 0.1,
        alpha = 1,
        tween = nil
      }
      droplet.tween = tween.new(0.4, droplet, {alpha = 0}, 'linear')
      table.insert(State.droplets, droplet)
    end
  end

  for i=1, #State.raindrops do
    local drop = State.raindrops[i]
    if drop.yE <= drop.splashPoint then
      drop.xS -= drop.vel.x * dt
      drop.yS -= drop.vel.y * dt
      drop.xE -= drop.vel.x * dt
      drop.yE -= drop.vel.y * dt
      gfx.line(drop.xS, drop.yS, drop.xE, drop.yE, gfx.COLOR_TRUE_WHITE)
    elseif drop.splashing == true then
      -- run the tween update here, when 'true' flag for removal
      local splash = drop.tween:update(dt)
      gfx.circ(drop.xE, drop.yE, drop.currRad, gfx.COLOR_TRUE_WHITE, drop.alpha)
      --dandelion.Spawn("new_splash", drop.xE, drop.yE)
      if splash == true then
        drop.remove = true
      end
    else
      gfx.circ(drop.xE, drop.yE, drop.rad, gfx.COLOR_TRUE_WHITE)
      Splash(drop.xE, drop.yE, 5)
      drop.splashing = true
      drop.currRad = 1
      drop.alpha = 1
      drop.tween = tween.new(0.5, drop, {currRad = drop.rad, alpha = 0}, 'linear')
    end
  end
  for i=1, #State.droplets do
    local drop = State.droplets[i]
    local check = drop.tween:update(dt)
    if check == true then
      drop.remove = true
    end
    drop.x += drop.xVel
    drop.y += drop.yVel
    drop.yVel += drop.grav
    gfx.px(drop.x, drop.y, gfx.COLOR_TRUE_WHITE, drop.alpha)
  end
  -- cleanup
  for i=#State.raindrops, 1, -1 do
    -- ok, working like a charm; once the splashing tween is implemented, change this to check for the removal flag
    if State.raindrops[i].remove == true then
      table.remove(State.raindrops, i)
    end
  end
  for i=#State.droplets, 1, -1 do
    if State.droplets[i].remove then
      table.remove(State.droplets, i)
    end
  end
end

function WaterBGInit()
  local gridX = gameW / 16 + 2
  print("gridX: " .. gridX)
  local gridY = gameH / 16 + 3
  local outerIterator = nil
  local innerIterator = nil
  if gridX > gridY then
    outerIterator = gridX
    innerIterator = gridY
  else
    outerIterator = gridY
    innerIterator = gridX
  end
  for i=1, outerIterator do
    for j=1, innerIterator do
      local waterTile = {
        x = (i - 2) * 16,
        y = (j - 2) * 16,
      }
      --print("waterTile.x: " .. waterTile.x)
      --print("waterTile.y: " .. waterTile.y)
      table.insert(State.agua, waterTile)
    end
  end
end

function WaterDraw(dt)
  -- some weird visual bug keeps messing with me here... very odd
  -- I wasn't rounding-off the results, of course...
  if State.aguaVals.x > 15 or State.aguaVals.x < -15 then
    State.aguaVals.x = 0
  end
  if State.aguaVals.y > 15 or State.aguaVals.y < -15 then
    State.aguaVals.y = 0
  end
  if State.time > State.aguaVals.t + 0.2 then
    State.aguaVals.t = State.time
    State.aguaVals.spr += 1
    if State.aguaVals.spr > 21 then
      State.aguaVals.spr = 17
    end
  end
  for i=1, #State.agua do
    local newX = math.floor(State.agua[i].x + State.aguaVals.x)
    local newY = math.floor(State.agua[i].y + State.aguaVals.y)
    gfx.spr(State.aguaVals.spr, newX, newY)
  end
end

function FishMaker(x, y, s)
  local fish = {
    x = x,
    y = y,
    spr = s,
    flip = false
  }
  table.insert(State.fish, fish)
end

function FishDraw(fish)
  for i=1, #fish do
    local xPos = fish[i].x + State.worldPos.x
    local yPos = fish[i].y + State.worldPos.y
    if xPos > -16 and xPos < gameW and yPos > -16 and yPos < gameH then
      gfx.spr_ex(fish[i].spr, xPos, yPos, fish[i].flip, false, 0, gfx.COLOR_TRUE_WHITE, 1)
    end
  end
end

function IslandMaker(x, y, w, h)
  local x = x
  local y = y
  local w = w
  local h = h
  --local tl = gfx.spr(9, x, y)
  local tl = {
    spr = 9,
    x = x,
    y = y 
  }
  table.insert(State.map, tl)
  local uTl = {
    spr = 69,
    x = x,
    y = y
  }
  table.insert(State.upperMap, uTl)
  for i=1, w do
    for j=1, h do
      local centerVal = 26
      local centerVars = {12, 13, 14, 15, 16, 28, 29, 30, 31, 32}
      if math.floor(math.random() * 10) < 2 then
        centerVal = centerVars[math.ceil(math.random(#centerVars))]
      end 
      local center = {
        spr = centerVal,
        x = x + 16 * i,
        y = y + 16 * j
      }
      table.insert(State.upperMap, center)
    end
    local top = {
      spr = 70,
      x = x + 16 * i,
      y = y
    }
    table.insert(State.upperMap, top)
    --local top = gfx.spr(10, x + 16 * i, y)
    local bot = {
      spr = 42,
      x = x + 16 * i,
      y = y + 16 + 16 * h
    }
    table.insert(State.map, bot)
    local uBot = {
      spr = 102,
      x = x + 16 * i,
      y = y + 16 + 16 * h
    }
    table.insert(State.upperMap, uBot)
    --local bot = gfx.spr(42, x + 16 * i, y + 16 + 16 * w)
  end
  for i=1, h do
    local left = {
      spr = 25,
      x = x,
      y = y + 16 * i
    }
    table.insert(State.map, left)
    local uLeft = {
      spr = 85,
      x = x,
      y = y + 16 * i
    }
    table.insert(State.upperMap, uLeft)
    --local left = gfx.spr(25, x, y + 16 * i)
    local right = {
      spr = 27,
      x = x + 16 + 16 * w,
      y = y + 16 * i
    }
    table.insert(State.map, right)
    local uRight = {
      spr = 87,
      x = x + 16 + 16 * w,
      y = y + 16 * i
    }
    table.insert(State.upperMap, uRight)
    --local right = gfx.spr(27, x + 16 + 16 * w, y + 16 * i)
  end
  local tr = {
    spr = 11,
    x = x + 16 + 16 * w,
    y = y
  }
  table.insert(State.map, tr)
  local uTr = {
    spr = 71,
    x = x + 16 + 16 * w,
    y = y
  }
  table.insert(State.upperMap, uTr)
  --local tr = gfx.spr(11, x + 16 + 16 * w, y)
  local bl = {
    spr = 41,
    x = x,
    y = y + 16 + 16 * h
  }
  table.insert(State.map, bl)
  local uBl = {
    spr = 101,
    x = x,
    y = y + 16 + 16 * h
  }
  table.insert(State.upperMap, uBl)
  --local bl = gfx.spr(41, x, y + 16 + 16 * h)
  local br = {
    spr = 43,
    x = x + 16 + 16 * w,
    y = y + 16 + 16 * h
  }
  table.insert(State.map, br)
  local uBr = {
    spr = 103,
    x = x + 16 + 16 * w,
    y = y + 16 + 16 * h
  }
  table.insert(State.upperMap, uBr)
  --local br = gfx.spr(43, x + 16 + 16 * w, y + 16 + 16 * h)
end

function ScrollMaker(x, y, w, h)
  local x = x
  State.scroll.x = x
  local y = y
  State.scroll.y = y
  local w = w
  State.scroll.width = w
  local h = h
  State.scroll.height = h
  local tl = {
    x = x,
    y = y,
    spr = 65
  }
  table.insert(State.scroll.map, tl)
  for i=1, w do
    for j=1, h do
      local top = {
        spr = 66,
        x = x + 16 * i,
        y = y
      }
      table.insert(State.scroll.map, top)
      local bot = {
        spr = 98,
        x = x + 16 * i,
        y = y + 48 + 16 * w
      }
      table.insert(State.scroll.map, bot)
      local left = {
        spr = 81,
        x = x,
        y = y + 16 * j
      }
      table.insert(State.scroll.map, left)
      local right = {
        spr = 83,
        x = x + 16 + 16 * w,
        y = y + 16 * j
      }
      table.insert(State.scroll.map, right)
      local center = {
        spr = 82,
        x = x + 16 * i,
        y = y + 16 * j
      }
      table.insert(State.scroll.map, center)
    end
  end
  local tr = {
    x = x + 16 + 16 * w,
    y = y,
    spr = 67
  }
  table.insert(State.scroll.map, tr)
  local bl = {
    x = x,
    y = y + 16 + 16 * h,
    spr = 97
  }
  table.insert(State.scroll.map, bl)
  local br = {
    x = x + 16 + 16 * w,
    y = y + 16 + 16 * h,
    spr = 99
  }
  table.insert(State.scroll.map, br)
  local emblem = {
    spr = 56,
    x = x + 8,
    y = y + 8
  }
  table.insert(State.scroll.map, emblem)
end

function ScrollDraw(map)
  local map = map
  for i=1, #map do
    --print(type(map[i].spr))
    if map[i].spr ~= 65 and map[i].spr ~= 66 and map[i].spr ~= 81 and map[i].spr ~= 82 then
      local offSetX = 1
      local offSetY = 1
      if map[i].spr == 67 then
        offSetY = 0
      end
      if map[i].spr == 97 then
        offSetX = 0
      end
      gfx.spr_ex(map[i].spr, map[i].x + offSetX, map[i].y + offSetY, false, false, 0, gfx.COLOR_BROWN, 1)
    end
    gfx.spr(map[i].spr, map[i].x, map[i].y)
  end
  local text = State.scroll.text
  local textDivs = math.ceil(#text / 16)
  print(textDivs)
  local width = (State.scroll.width + 1) * 16
  print("width: " .. width)
  local height = State.scroll.height
  local textW, textH = usagi.measure_text(text)
  -- ok... so first we need the width / height of the scroll
  -- next, we measure the text and see if it exceeds the width of the scroll
  -- if so, text should be broken into multiple shorter lengths
  -- use a for loop to break the string down into multiple sub-strings, store them locally and then use another for loop to draw the text at the approapriate x/y
  -- should be able to do this all in a single loop
  -- well this 'works' but it truncates words and starts lines with empty spaces
  -- new solution... measure text blocks incrementally 
  --local divisions = math.ceil(#text / 16)
  --[[for i=1, 1 do
    local endIndex = i * 16
    local startIndex = endIndex - 15
    local textPiece = text:sub(startIndex, endIndex)
    gfx.text(textPiece, State.scroll.x + 8, State.scroll.y + (16 * i), gfx.COLOR_BLACK)
  end]]
  local test = text:find("_")
  print(test)
  local textLine = ""
  local startInd = 1
  local textCols = 1
  while #text > 0 do
    local newInd = text:find("_")
    if newInd then
      local textExcerpt = text:sub(startInd, newInd)
      local lineW, lineH = usagi.measure_text(textLine)
      local exW, exH = usagi.measure_text(textExcerpt)
      local widthCheck = lineW + exW
      if widthCheck <= width then
        textLine = textLine .. text:sub(startInd, newInd)
        text = text:sub(newInd + 1, -1)
      elseif textCols <= height then
        gfx.text(textLine, State.scroll.x + 8, State.scroll.y + 16 + (16 * textCols), gfx.COLOR_BLACK)
        textCols += 1
        textLine = ""
      else
        text = ""
        gfx.spr(6, State.scroll.x + State.scroll.width * 16 + 8, State.scroll.y + (State.scroll.height + 1) * 16 - 4)
      end
      -- well the text is updating correctly, but textLine isn't... at least not past the first pass
      -- I must be fucking up the indices somehow
      -- well the good news is that this should work properly once I solve the update issue and turn this into a while loop
      -- lol well of course I'm fucking up indices, i keep truncating sections of the string and changing them...
      -- so, after textLine gets updated it should be measured using measure_text
      -- actually, that's backwards... the potential concatenated addition should be measured and added to the measurement of textLine to see if that addition would cause the text to overrun
      -- if not, add it and move on, but if so, draw the line of text and start a new textLine
      -- i may have to store the text lines in a table but I'm not 100% on that, and it would mean another loop
      -- nope, just conditionally draw text, no storage needed
      -- next up, check if text runs off the bottom of the scroll, and work out a system to address what happens if it does
    else
      gfx.text(textLine, State.scroll.x + 8, State.scroll.y + 16 + (16 * textCols), gfx.COLOR_BLACK)
      gfx.text(text:sub(1, -1), State.scroll.x + 8, State.scroll.y + 16 + (16 * (textCols + 1)), gfx.COLOR_BLACK)
      text = ""
    end
  end
  --gfx.spr(58, 64, 84 - 4)
  --gfx.text("x " .. 75, 64 + 16, 84, gfx.COLOR_BLACK)
end

function MapDraw(map)
  local map = map
  for i=1, #map do
    local xPos = map[i].x + State.worldPos.x
    local yPos = map[i].y + State.worldPos.y
    if xPos > -16 and xPos < gameW and yPos > -16 and yPos < gameH then
      gfx.spr(map[i].spr, xPos, yPos)
    end
  end
end

function InputHandler(dt, inputFactor)
  if State.scrolling then
    if input.held(input.LEFT) then
      State.aguaVals.x += dt * inputFactor
      State.worldPos.x += dt * inputFactor
    end
    if input.held(input.RIGHT) then
      State.aguaVals.x -= dt * inputFactor
      State.worldPos.x -= dt * inputFactor
    end
    if input.held(input.UP) then
      State.aguaVals.y += dt * inputFactor
      State.worldPos.y += dt * inputFactor
    end
    if input.held(input.DOWN) then
      State.aguaVals.y -= dt * inputFactor
      State.worldPos.y -= dt * inputFactor
    end
    if input.pressed(input.BTN1) then
      print("worldPos.x: " .. State.worldPos.x)
      print("worldPos.y: " .. State.worldPos.y)
      for i=1, #State.map do
        if State.map[i].spr == 9 then
          print("screen width: " .. gameW)
          print("screen height: ".. gameH)
          print("mapX: " .. State.map[i].x + State.worldPos.x)
          print("mapY: " .. State.map[i].y + State.worldPos.y)
        end
      end
    end
  end
  if input.pressed(input.MOUSE_LEFT) then
    local x, y = input.mouse()
  end
end

local dXY = {x = 16 * 18, y = 16}

function Compass(dest)
  local compassDisplay = gfx.sspr(0, 32, 96, 32, 7 * 16, 0)
  local compassFlair = gfx.spr(44, (7 * 16) + 41, 8)
  -- establish radius of compass
  local radius = 7
  -- define center of compass as a vector
  local compCent = {x = (7 * 16) + (3 * 16), y = 16}
  -- define the x/y vector compass should point to
  --local destX, destY = input.mouse()
  local dest = dest
  -- get angle from vectors
  local getAng = math.atan(compCent.y - dest.y - State.worldPos.y, compCent.x - dest.x - State.worldPos.x)
  -- get new vector from angle
  local getVec = util.vec_from_angle(getAng, radius)
  -- draw needle at compass center, subtracted by the new vector and the offset to center it, rotated by the angle
  local needle = gfx.spr_ex(40, compCent.x - getVec.x - 8, compCent.y - getVec.y - 8, false, false, getAng, gfx.COLOR_TRUE_WHITE, 1)
end

local displayNum = 0

function DrawGrid()
  if input.pressed(input.BTN3) then
    displayNum += 1
    if displayNum > 2 then
      displayNum = 0
    end
  end
  for i=1, gridW do
    gfx.line(16 * i, 0, 16 * i, usagi.GAME_H, gfx.COLOR_RED)
    -- commented-out not because it doesn't work, but because grids are too small for the text
    -- well this might work instead
    for j=1, gridH do
      gfx.line(0, 16 * j, usagi.GAME_W, 16 * j, gfx.COLOR_RED)
      local textW = tostring(i - 1)
      local textH = tostring(j - 1)
      local textChoice = ''
      if displayNum > 0 then
        if displayNum < 2 then
          textChoice = textW
        else
          textChoice = textH
        end
      end
      local wi, hi = usagi.measure_text(textW)
      local wj, hj = usagi.measure_text(textH)
      gfx.text_ex(textChoice, (16 * (i - 1)), (16 * (j - 1)), 1, 0, gfx.COLOR_WHITE, 1, 0)
    end
  end
end

function Snow(dir, dur, dt)
  local dir = dir
  local dur = dur
  local driftVal = {-15, 15}
  if dir == 'l' then
    driftVal = {-15, -5}
  elseif dir == 'r' then
    driftVal = {5, 15}
  end
  -- linear seems to be the way to go here
  local tweenTypes = {'linear'}
  while #State.snowflakes < State.flakeNum.currFlakes do
    local startPoint = math.random(gameW)
    if dir == 'l' then
      startPoint = math.random(gameW + 50)
    elseif dir == 'r' then
      startPoint = math.random(-50, gameW)
    end
    local snowFlake = {
      x = startPoint,
      y = 0,
      endPoint = math.random(gameH + 50),
      snowTween = nil,
      alpha = 1,
      melt = false
    }
    snowFlake.snowTween = tween.new(dur, snowFlake, {x = snowFlake.x + math.random(driftVal[1], driftVal[2])}, tweenTypes[math.random(#tweenTypes)])
    table.insert(State.snowflakes, snowFlake)
  end
  for i=1, #State.snowflakes do
    local flake = State.snowflakes[i]
    if not flake.melt then
      flake.y += 1
    end
    -- hah, this won't work because flake.x is being overwritten by the tween... maybe if I run it after the update?
    -- well that 'worked' in that it did overwrite the tween positioning, but then the update runs again and it jumps back
    -- so, the solution is altering the parameters of the math.random in the tween based on the value of dir
    if flake.y >= flake.endPoint and flake.melt == false then
      flake.melt = true
      flake.snowTween = tween.new(1, flake, {alpha = 0}, 'linear')
    end
    local flakeCheck = flake.snowTween:update(dt)
    if flakeCheck == true then
      if flake.melt == true then
        flake.remove = true
      else
        flake.snowTween = tween.new(dur, flake, {x = flake.x + math.random(driftVal[1], driftVal[2])}, tweenTypes[math.random(#tweenTypes)])
      end
    end
    gfx.px(flake.x, flake.y, gfx.COLOR_TRUE_WHITE, flake.alpha)
  end
  for i=#State.snowflakes, 1, -1 do
    if State.snowflakes[i].remove == true then
      table.remove(State.snowflakes, i)
    end
  end
end

function BarsTransition(dt)
  local colour = gfx.COLOR_BLACK
  local aspectRatio = gameW / gameH
  for i=1, gameH do
    if i % 2 == 0 then
      -- right-hand side
      -- draw left-to-right
      -- 1.78 is hard-coded game width divided by game height, it should be dynamic so that it'll operate correctly if the size of the screen isn't set to the default
      -- offset all of these lines so that they start off the side of the screen
      gfx.line(gameW, i, gameW * 2 - (i * aspectRatio) - barsOffset.x, i, colour)
    else
      -- left-hand side
      -- draw right-to-left
      -- so, draw should always originate from 0, and get offset by i * offset value
      -- then use a linear tween to move across the screen
      gfx.line(0, i, -(i * aspectRatio) + barsOffset.x, i, colour)
    end
  end
end

function _update(dt)
  State.time += dt
  InputHandler(dt, 60)
  if input.pressed(input.BTN1) then
    if State.raining then
      dropsTween = tween.new(10, drops, {currDrops = 0}, 'outCubic')
    end
  end
end

function _draw(dt)
  --gfx.clear(gfx.COLOR_BLACK)
  gfx.clear(gfx.COLOR_INDIGO)
  dandelion.DrawExcept()
  -- map should do initial draw, then water should draw, and finally a third pass to draw land that's over water.
  -- this would be a lot goddamn easier if z-index existed, should ask about that on the discord
  MapDraw(State.map)
  FishDraw(State.fish)
  WaterDraw(dt)
  MapDraw(State.upperMap)
  Compass(State.compDest)
  ScrollDraw(State.scroll.map)
  if State.raining then
    dropsTween:update(dt)
    drops.currDrops = math.floor(drops.currDrops)
    Rain(dt)
  else
    State.raindrops = {}
    drops.currDrops = 1
  end
  if State.snowing or #State.snowflakes > 0 then
    State.flakesTween:update(dt)
    State.flakeNum.currFlakes = math.floor(State.flakeNum.currFlakes)
    Snow('c', 1, dt)
  end
  if barsTween ~= nil then
    BarsTransition(dt)
    local barsCheck = barsTween:update(dt)
    if barsCheck == true then
      print("alakazam!")
      if barsOffset.x == 0 then
        barsTween = nil
        return
      end
      barsTween = tween.new(2, barsOffset, {x = 0}, 'linear')
    end
  end
  --DrawGrid()
end