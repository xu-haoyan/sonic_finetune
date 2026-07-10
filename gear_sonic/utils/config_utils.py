import math

from omegaconf import OmegaConf


def register_rl_resolvers():
    resolvers = {
        "eval": eval,
        "if": lambda pred, a, b: a if pred else b,
        "eq": lambda x, y: x.lower() == y.lower(),
        "sqrt": lambda x: math.sqrt(float(x)),
        "sum": lambda x: sum(x),
        "ceil": lambda x: math.ceil(x),
        "int": lambda x: int(x),
        "len": lambda x: len(x),
        "sum_list": lambda values: sum(values),
    }
    for name, resolver in resolvers.items():
        if not OmegaConf.has_resolver(name):
            OmegaConf.register_new_resolver(name, resolver)
