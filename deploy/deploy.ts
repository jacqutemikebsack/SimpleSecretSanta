// deploy/01_deploy_SimpleSecretSanta.ts
import { DeployFunction } from "hardhat-deploy/types";
import { HardhatRuntimeEnvironment } from "hardhat/types";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployments, getNamedAccounts, artifacts, network } = hre;
  const { deploy, log, execute, read } = deployments;
  const { deployer } = await getNamedAccounts();

  // sanity: конструктор без аргументов
  const art = await artifacts.readArtifact("SimpleSecretSanta");
  const ctor = (art.abi as any[]).find((x) => x.type === "constructor");
  log(
    `Constructor inputs: ${ctor?.inputs?.length ?? 0} ${
      ctor?.inputs ? JSON.stringify(ctor.inputs) : ""
    }`
  );

  // деплой
  const deployment = await deploy("SimpleSecretSanta", {
    from: deployer,
    args: [],
    log: true,
    // waitConfirmations: network.live ? 2 : 0,
  });
  log(`✅ SimpleSecretSanta deployed at: ${deployment.address}`);

  // опционально: вывести версию
  try {
    const version: string = await read("SimpleSecretSanta", "version");
    log(`ℹ️ version(): ${version}`);
  } catch {
    /* ignore if view fails on local */
  }

  // ────────── post-deploy (необязательно) ──────────
  const shouldClose = process.env.SANTA_CLOSE === "1";
  const shouldDraw  = process.env.SANTA_DRAW === "1";

  if (shouldClose || shouldDraw) {
    try {
      const registrationOpen: boolean = await read("SimpleSecretSanta", "registrationOpen");
      const drawn: boolean = await read("SimpleSecretSanta", "drawn");
      log(`State before actions → registrationOpen=${registrationOpen}, drawn=${drawn}`);

      if (shouldClose && registrationOpen) {
        await execute(
          "SimpleSecretSanta",
          { from: deployer, log: true },
          "closeRegistration"
        );
        log("✅ Registration closed");
      } else if (shouldClose) {
        log("ℹ️ Registration already closed — skip closeRegistration");
      }

      if (shouldDraw) {
        const nowOpen: boolean = await read("SimpleSecretSanta", "registrationOpen");
        const nowDrawn: boolean = await read("SimpleSecretSanta", "drawn");

        if (nowOpen) {
          log("⚠️ Cannot draw while registration is open. Skip draw()");
        } else if (nowDrawn) {
          log("ℹ️ Already drawn — skip draw()");
        } else {
          await execute(
            "SimpleSecretSanta",
            { from: deployer, log: true, gasLimit: 3_000_000 },
            "draw"
          );
          log("✅ Draw completed");
        }
      }
    } catch (e: any) {
      log(`❌ Post-deploy action failed: ${e?.message ?? e}`);
    }
  } else {
    log("ℹ️ No post-deploy actions (use SANTA_CLOSE=1 and/or SANTA_DRAW=1 to enable).");
  }
};

export default func;
func.id = "deploy_SimpleSecretSanta";
func.tags = ["SimpleSecretSanta"];
