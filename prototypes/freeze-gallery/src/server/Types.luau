--!strict

export type Role = "Guard" | "Thief"
export type Status = "Free" | "Posed" | "Caught"

export type Body = {
	Model: Model,
	Root: BasePart,
	Humanoid: Humanoid,
	IsBot: boolean,
	IsHidden: boolean,
	Hidden: { [Instance]: number },
	Light: SpotLight?,
	Props: { Instance },
	Canvas: BasePart?,
}

export type Brain = {
	Goal: string,
	Index: number?,
	WaitUntil: number,
	NoticedAt: number?,
	Reaction: number,
	PatrolIndex: number,
	Suspicion: { [number]: number },
	ChaseId: number?,
	LastSeen: Vector3?,
	DwellSince: number?,
	StuckAt: Vector3?,
	StuckSince: number,
}

export type Actor = {
	Id: number,
	Name: string,
	Player: Player?,
	Role: Role,
	Status: Status,
	Body: Body,
	PlinthIndex: number?,
	Carrying: number?,
	Strain: number,
	StrainAt: number,
	Seed: number,
	PosedAt: number,
	Brain: Brain,
	IsRespawning: boolean,
}

export type PlinthState = {
	Part: BasePart,
	Statue: Model?,
	PoseIndex: number,
	ActorId: number?,
}

export type PaintingState = {
	Canvas: BasePart,
	Prompt: ProximityPrompt,
	State: "Wall" | "Carried" | "Gone",
}

export type Gallery = {
	Folder: Folder,
	Statues: Folder,
	Plinths: { PlinthState },
	Paintings: { PaintingState },
}

return {}
